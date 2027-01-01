from django.conf import settings
from django.core.files.base import ContentFile
from django.core.files.storage import storages
from django.http import Http404
from django.utils import timezone
from django.views.decorators.cache import cache_control
from django.views.static import serve
from rest_framework import status
from rest_framework.parsers import MultiPartParser
from rest_framework.permissions import AllowAny, IsAuthenticated, IsAuthenticatedOrReadOnly
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle
from rest_framework.views import APIView

from .models import PUBLIC_FOLDERS, Media
from . import targets
from .processing import BadImage, process_image
from .video import BadVideo, VideoUnavailable, process_video


def file_url(request, field):
    """Absolute URL of a stored picture: the bucket's own URL, or our file view when local."""
    if not field or not field.name:
        return None
    storage = storages['public_media']
    if getattr(settings, 'R2_ENABLED', False):
        return storage.url(field.name)
    return request.build_absolute_uri(f'{settings.MEDIA_URL}{field.name}')


def media_json(request, m):
    out = {
        'id': str(m.id),
        'kind': m.kind,
        'purpose': m.purpose,
        'target_id': m.target_id,
        'url': file_url(request, m.file),
        'thumb_url': file_url(request, m.thumb),
        'width': m.width,
        'height': m.height,
        'status': m.status,
        'taken_on_site': m.taken_on_site,
        'mine': bool(request.user.is_authenticated and m.owner_id == request.user.pk),
        'created_at': m.created_at,
    }
    if out['mine'] or (request.user.is_authenticated and targets.is_staff(request.user)):
        out['review_note'] = m.review_note
        out['reviewed_at'] = m.reviewed_at
    return out


def avatar_url(request, user):
    m = Media.objects.filter(
        purpose=Media.Purpose.AVATAR, target_id=str(user.pk), status=Media.Status.APPROVED,
    ).first()
    return file_url(request, m.thumb) if m else None


PUBLIC_FOLDERS_PREFIXES = tuple(f'{f}/' for f in PUBLIC_FOLDERS)


class AvatarView(APIView):
    """POST /api/v1/media/avatar/ — set the signed-in user's picture; DELETE removes it."""

    permission_classes = [IsAuthenticated]
    parser_classes = [MultiPartParser]
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = 'media_upload'

    def post(self, request):
        upload = request.FILES.get('file')
        if upload is None:
            return Response({'detail': 'Choose a picture.'}, status=status.HTTP_400_BAD_REQUEST)
        try:
            done = process_image(upload.read(), avatar=True)
        except BadImage as exc:
            return Response({'detail': str(exc)}, status=status.HTTP_400_BAD_REQUEST)
        Media.objects.filter(
            purpose=Media.Purpose.AVATAR, target_id=str(request.user.pk),
        ).delete()
        m = Media(
            owner=request.user, purpose=Media.Purpose.AVATAR, target_id=str(request.user.pk),
            width=done.width, height=done.height, size_bytes=len(done.full),
        )
        m.file.save('avatar.webp', ContentFile(done.full), save=False)
        m.thumb.name = m.file.name
        m.save()
        return Response({'avatar_url': file_url(request, m.thumb)}, status=status.HTTP_201_CREATED)

    def delete(self, request):
        Media.objects.filter(
            purpose=Media.Purpose.AVATAR, target_id=str(request.user.pk),
        ).delete()
        return Response(status=status.HTTP_204_NO_CONTENT)


class MediaListCreateView(APIView):
    """GET  /api/v1/media/?purpose=place&target_id=<id>  — pictures anyone may see.
    POST /api/v1/media/ (multipart: file, purpose, target_id) — attach a picture."""

    permission_classes = [IsAuthenticatedOrReadOnly]
    parser_classes = [MultiPartParser]

    def get_throttles(self):
        if self.request.method == 'POST':
            t = ScopedRateThrottle()
            self.throttle_scope = 'media_upload'
            return [t]
        return []

    def get(self, request):
        purpose = request.query_params.get('purpose')
        target_id = request.query_params.get('target_id')
        if purpose not in (Media.Purpose.PLACE, Media.Purpose.REPORT, Media.Purpose.VEHICLE) or not target_id:
            return Response({'detail': 'purpose and target_id are required.'}, status=400)
        if purpose == Media.Purpose.VEHICLE:
            # Vehicle pictures are private to the people who can see that vehicle.
            from vehicles.scoping import vehicles_for
            access = targets.access_for(request)
            if not request.user.is_authenticated or access is None \
                    or not vehicles_for(access).filter(pk=target_id).exists():
                raise Http404
        qs = targets.visible_to(
            Media.objects.filter(purpose=purpose, target_id=str(target_id)), request.user,
        )
        return Response([media_json(request, m) for m in qs[:60]])

    def post(self, request):
        purpose = request.data.get('purpose')
        target_id = str(request.data.get('target_id') or '')
        upload = request.FILES.get('file')
        if upload is None:
            return Response({'detail': 'Choose a picture.'}, status=400)
        rules = targets.resolve(purpose, target_id, request.user, targets.access_for(request))
        is_video = request.data.get('kind') == Media.Kind.VIDEO
        existing = Media.objects.filter(
            purpose=purpose, target_id=target_id,
            kind=Media.Kind.VIDEO if is_video else Media.Kind.IMAGE)
        per_user, total = (rules.video_per_user, rules.video_total) if is_video \
            else (rules.per_user, rules.total)
        noun = 'videos' if is_video else 'pictures'
        if per_user == 0:
            return Response({'detail': 'Videos cannot be added here.'}, status=400)
        if existing.filter(owner=request.user).count() >= per_user:
            return Response({'detail': f'You can add up to {per_user} {noun} here.'}, status=400)
        if existing.count() >= total:
            return Response({'detail': f'This already has the most {noun} it can hold.'}, status=400)
        if is_video:
            try:
                clip = process_video(upload.read())
            except BadVideo as exc:
                return Response({'detail': str(exc)}, status=400)
            except VideoUnavailable as exc:
                return Response({'detail': str(exc)}, status=503)
            m = Media(
                owner=request.user, kind=Media.Kind.VIDEO, purpose=purpose, target_id=target_id,
                width=clip.width, height=clip.height, size_bytes=len(clip.video),
                status=rules.status,
            )
            m.file.save('clip.mp4', ContentFile(clip.video), save=False)
            m.thumb.save('poster.jpg', ContentFile(clip.poster), save=False)
            m.save()
            _tell_owner_of_media(m, request.user)
            return Response(media_json(request, m), status=status.HTTP_201_CREATED)
        try:
            done = process_image(upload.read())
        except BadImage as exc:
            return Response({'detail': str(exc)}, status=400)
        on_site = bool(done.gps and rules.point and targets.metres(done.gps, rules.point) <= targets.ON_SITE_METRES)
        m = Media(
            owner=request.user, purpose=purpose, target_id=target_id, width=done.width,
            height=done.height, size_bytes=len(done.full), status=rules.status, taken_on_site=on_site,
        )
        m.file.save('photo.webp', ContentFile(done.full), save=False)
        m.thumb.save('thumb.webp', ContentFile(done.thumb), save=False)
        m.save()
        _tell_owner_of_media(m, request.user)
        return Response(media_json(request, m), status=status.HTTP_201_CREATED)


def _tell_owner_of_media(m, actor):
    """The person who added a place or report hears when someone else adds a picture or video to it."""
    if m.purpose not in (Media.Purpose.PLACE, Media.Purpose.REPORT):
        return  # not a community item
    try:
        from places import alerts
        from places.models import Place, RoadReport
        model = Place if m.purpose == Media.Purpose.PLACE else RoadReport
        obj = model.objects.filter(pk=m.target_id).select_related('created_by').first()
        if obj is not None:
            noun = 'video' if m.kind == Media.Kind.VIDEO else 'picture'
            what = f'"{obj.name}"' if m.purpose == Media.Purpose.PLACE else 'your road report'
            alerts.tell_staff(actor, f'New {noun} to look at', f'A {noun} was added to {what.replace("your road report", "a road report")}'
                              + (' and is waiting for review.' if m.status != Media.Status.APPROVED else '.'),
                              f'staff-media-{m.pk}', 'place' if m.purpose == Media.Purpose.PLACE else 'road_report', obj.pk)
            if m.status != Media.Status.APPROVED:
                return  # the owner hears once a moderator approves it
            alerts.tell_owner(obj, actor, f'Someone added a {noun}', f'A community member added a {noun} to {what}.', f'media-{m.pk}')
    except Exception:  # pragma: no cover - never block an upload
        pass


class MediaDetailView(APIView):
    """DELETE /api/v1/media/<id>/ — the owner (or staff) removes a picture."""

    permission_classes = [IsAuthenticated]

    def delete(self, request, pk):
        m = Media.objects.filter(pk=pk).first()
        if m is None or not (m.owner_id == request.user.pk or request.user.is_staff):
            raise Http404
        m.delete()
        return Response(status=status.HTTP_204_NO_CONTENT)


@cache_control(public=True, max_age=86400)
def serve_public_file(request, path):
    """Public pictures when stored on local disk, at /media/<folder>/... Only the picture
    folders are reachable, so private files (payment proofs) in the same MEDIA_ROOT can never
    be fetched this way."""
    if '..' in path or not path.startswith(PUBLIC_FOLDERS_PREFIXES):
        raise Http404
    return serve(request, path, document_root=str(settings.MEDIA_ROOT))


class PendingMediaView(APIView):
    """GET /api/v1/media/pending/ — the moderators' queue of pictures awaiting review."""

    permission_classes = [IsAuthenticated]

    def get(self, request):
        if not targets.is_staff(request.user):
            raise Http404
        wanted = [Media.Status.HIDDEN, Media.Status.REJECTED] if request.query_params.get('status') == 'hidden' \
            else [Media.Status.PENDING]
        qs = Media.objects.filter(status__in=wanted).select_related('owner')[:100]
        return Response([
            {**media_json(request, m), 'owner': m.owner.get_username()} for m in qs
        ])


class MediaReviewView(APIView):
    """POST /api/v1/media/<id>/review/ {"action": "approve" | "hide"} — moderators only."""

    permission_classes = [IsAuthenticated]

    def post(self, request, pk):
        if not targets.is_staff(request.user):
            raise Http404
        m = Media.objects.filter(pk=pk).first()
        if m is None:
            raise Http404
        action = request.data.get('action')
        if action not in ('approve', 'hide', 'reject'):
            return Response({'detail': 'action must be approve, reject or hide.'}, status=400)
        reason = str(request.data.get('reason') or '').strip()[:280]
        if action == 'reject' and len(reason) < 3:
            return Response({'detail': 'Give a reason or pick a template.'}, status=400)
        m.status = {'approve': Media.Status.APPROVED, 'hide': Media.Status.HIDDEN, 'reject': Media.Status.REJECTED}[action]
        m.review_note = '' if action == 'approve' else reason
        m.reviewed_at = timezone.now()
        m.save(update_fields=['status', 'review_note', 'reviewed_at'])
        from places import moderation as _mod
        _mod.record(request.user, f'media.{action}', 'media', m.pk, f'{m.kind} on {m.purpose}', reason=reason)
        if m.owner_id != request.user.pk:
            from notifications.service import notify
            noun = 'video' if m.kind == Media.Kind.VIDEO else 'picture'
            notify(m.owner, 'moderation',
                   f'Your {noun} was approved' if action == 'approve'
                   else f'Your {noun} was {"rejected" if action == "reject" else "hidden"}',
                   'It is now visible on the community map.' if action == 'approve'
                   else (f'Reason: {reason}. ' if reason else '') + 'Open My contributions to see it or appeal.',
                   {'screen': 'contributions', 'target_type': m.purpose if m.purpose != 'report' else 'road_report', 'target_id': m.target_id}
                   if action == 'approve' else
                   {'screen': 'contributions', 'target_type': 'media', 'target_id': str(m.pk), 'can_appeal': True,
                    'parent_type': 'road_report' if m.purpose == 'report' else m.purpose, 'parent_id': m.target_id})
        return Response(media_json(request, m))
