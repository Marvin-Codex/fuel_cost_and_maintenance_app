from django.conf import settings
from django.core.files.base import ContentFile
from django.core.files.storage import storages
from django.http import Http404
from django.views.decorators.cache import cache_control
from django.views.static import serve
from rest_framework import status
from rest_framework.parsers import MultiPartParser
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle
from rest_framework.views import APIView

from .models import PUBLIC_FOLDERS, Media
from .processing import BadImage, process_image


def file_url(request, field):
    """Absolute URL of a stored picture: the bucket's own URL, or our file view when local."""
    if not field or not field.name:
        return None
    storage = storages['public_media']
    if getattr(settings, 'R2_ENABLED', False):
        return storage.url(field.name)
    return request.build_absolute_uri(f'{settings.MEDIA_URL}{field.name}')


def media_json(request, m):
    return {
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
        'created_at': m.created_at,
    }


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
