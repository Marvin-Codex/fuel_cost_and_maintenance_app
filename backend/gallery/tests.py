import io
import shutil
import tempfile

from django.contrib.auth import get_user_model
from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import override_settings
from django.urls import reverse
from PIL import Image
from rest_framework.test import APITestCase

from .models import Media

User = get_user_model()
TMP = tempfile.mkdtemp()
STORAGES = {
    'default': {'BACKEND': 'django.core.files.storage.FileSystemStorage'},
    'staticfiles': {'BACKEND': 'django.contrib.staticfiles.storage.StaticFilesStorage'},
    'public_media': {
        'BACKEND': 'django.core.files.storage.FileSystemStorage',
        'OPTIONS': {'location': TMP, 'base_url': '/media/'},
    },
}


def png(size=(900, 600), fmt='PNG'):
    buf = io.BytesIO()
    Image.new('RGB', size, (200, 30, 30)).save(buf, fmt)
    return SimpleUploadedFile('p.png', buf.getvalue(), content_type='image/png')


@override_settings(STORAGES=STORAGES, MEDIA_ROOT=TMP)
class AvatarTests(APITestCase):
    @classmethod
    def tearDownClass(cls):
        super().tearDownClass()
        shutil.rmtree(TMP, ignore_errors=True)

    def setUp(self):
        # The field resolved its storage at import time, so point it at the temp folder.
        from django.core.files.storage import FileSystemStorage
        tmp_storage = FileSystemStorage(location=TMP, base_url='/media/')
        for name in ('file', 'thumb'):
            field = Media._meta.get_field(name)
            self.addCleanup(setattr, field, 'storage', field.storage)
            field.storage = tmp_storage
        self.user = User.objects.create_user('ann', password='pw-12345-x')
        self.client.force_authenticate(self.user)

    def upload(self, f):
        return self.client.post(reverse('gallery:avatar'), {'file': f}, format='multipart')

    def test_upload_resizes_square_and_shows_on_profile(self):
        res = self.upload(png())
        self.assertEqual(res.status_code, 201)
        url = res.json()['avatar_url']
        self.assertTrue(url)
        m = Media.objects.get()
        self.assertEqual((m.width, m.height), (256, 256))
        me = self.client.get('/api/v1/auth/me/').json()
        self.assertEqual(me['avatar_url'], url)
        # The stored file is served publicly (no sign-in needed).
        self.client.force_authenticate(None)
        r = self.client.get(url)
        self.assertIn('/media/avatars/', url)
        self.assertEqual(r.status_code, 200, (url, Media.objects.get().file.name))

    def test_replacing_keeps_one_picture(self):
        self.upload(png())
        self.upload(png((300, 300)))
        self.assertEqual(Media.objects.count(), 1)

    def test_remove(self):
        self.upload(png())
        self.assertEqual(self.client.delete(reverse('gallery:avatar')).status_code, 204)
        self.assertEqual(Media.objects.count(), 0)
        self.assertIsNone(self.client.get('/api/v1/auth/me/').json()['avatar_url'])

    def test_rejects_non_images_and_svg(self):
        bad = SimpleUploadedFile('x.png', b'<svg xmlns="http://www.w3.org/2000/svg"/>', content_type='image/png')
        self.assertEqual(self.upload(bad).status_code, 400)
        self.assertEqual(self.upload(SimpleUploadedFile('x.png', b'not an image')).status_code, 400)

    def test_requires_sign_in(self):
        self.client.force_authenticate(None)
        self.assertEqual(self.upload(png()).status_code, 401)

    def test_only_public_folder_is_served(self):
        self.assertEqual(self.client.get('/media/payment_proofs/2026/01/x.jpg').status_code, 404)

    def test_cannot_delete_someone_elses_media(self):
        self.upload(png())
        m = Media.objects.get()
        other = User.objects.create_user('bob', password='pw-12345-x')
        self.client.force_authenticate(other)
        self.assertEqual(self.client.delete(reverse('gallery:media-detail', args=[m.pk])).status_code, 404)


@override_settings(STORAGES=STORAGES, MEDIA_ROOT=TMP)
class PlacePhotoTests(APITestCase):
    def setUp(self):
        from django.core.files.storage import FileSystemStorage
        tmp_storage = FileSystemStorage(location=TMP, base_url='/media/')
        for name in ('file', 'thumb'):
            field = Media._meta.get_field(name)
            self.addCleanup(setattr, field, 'storage', field.storage)
            field.storage = tmp_storage
        from places.models import Category, Place
        cat = Category.objects.create(name='Garage', slug='garage')
        self.place = Place.objects.create(
            category=cat, name='Joe Garage', latitude=0.35, longitude=32.58,
            status=Place.Status.APPROVED)
        self.user = User.objects.create_user('ann', password='pw-12345-x')
        self.staff = User.objects.create_user('mod', password='pw-12345-x', is_staff=True)

    def post(self, user, f=None, target=None, purpose='place'):
        self.client.force_authenticate(user)
        return self.client.post('/api/v1/media/', {
            'file': f or png(), 'purpose': purpose, 'target_id': str(target or self.place.pk),
        }, format='multipart')

    def test_user_photo_waits_for_review_then_shows_publicly(self):
        res = self.post(self.user)
        self.assertEqual(res.status_code, 201)
        self.assertEqual(res.json()['status'], 'pending')
        mid = res.json()['id']
        # Not visible to the public or in the place summary yet.
        self.client.force_authenticate(None)
        q = f'/api/v1/media/?purpose=place&target_id={self.place.pk}'
        self.assertEqual(self.client.get(q).json(), [])
        # The uploader sees their own pending picture.
        self.client.force_authenticate(self.user)
        self.assertEqual(len(self.client.get(q).json()), 1)
        # Moderator approves it.
        self.client.force_authenticate(self.staff)
        self.assertEqual(len(self.client.get('/api/v1/media/pending/').json()), 1)
        self.assertEqual(self.client.post(f'/api/v1/media/{mid}/review/', {'action': 'approve'}).status_code, 200)
        self.client.force_authenticate(None)
        self.assertEqual(len(self.client.get(q).json()), 1)
        detail = self.client.get(f'/api/v1/places/{self.place.pk}/').json()
        self.assertEqual(detail['photo_count'], 1)
        self.assertTrue(detail['cover_url'])

    def test_staff_photos_publish_immediately(self):
        self.assertEqual(self.post(self.staff).json()['status'], 'approved')

    def test_limits_per_user(self):
        for _ in range(5):
            self.assertEqual(self.post(self.user).status_code, 201)
        self.assertEqual(self.post(self.user).status_code, 400)

    def test_regular_users_cannot_moderate(self):
        mid = self.post(self.user).json()['id']
        self.client.force_authenticate(self.user)
        self.assertEqual(self.client.get('/api/v1/media/pending/').status_code, 404)
        self.assertEqual(self.client.post(f'/api/v1/media/{mid}/review/', {'action': 'approve'}).status_code, 404)

    def test_hidden_place_and_unknown_target_are_404(self):
        from places.models import Place
        Place.objects.filter(pk=self.place.pk).update(status=Place.Status.HIDDEN)
        self.assertEqual(self.post(self.user).status_code, 404)
        self.assertEqual(self.post(self.user, target='not-a-uuid').status_code, 404)

    def test_report_photos_publish_immediately(self):
        from places.models import RoadReport
        from datetime import timedelta
        from django.utils import timezone
        r = RoadReport.objects.create(kind='pothole', latitude=0.35, longitude=32.58,
                                      created_by=self.user, expires_at=timezone.now() + timedelta(days=1))
        res = self.post(self.user, target=r.pk, purpose='report')
        self.assertEqual(res.status_code, 201)
        self.assertEqual(res.json()['status'], 'approved')

    def test_anonymous_cannot_upload(self):
        self.client.force_authenticate(None)
        res = self.client.post('/api/v1/media/', {'file': png(), 'purpose': 'place', 'target_id': str(self.place.pk)}, format='multipart')
        self.assertEqual(res.status_code, 401)


@override_settings(STORAGES=STORAGES, MEDIA_ROOT=TMP)
class VehiclePhotoTests(APITestCase):
    def setUp(self):
        from django.core.files.storage import FileSystemStorage
        tmp_storage = FileSystemStorage(location=TMP, base_url='/media/')
        for name in ('file', 'thumb'):
            field = Media._meta.get_field(name)
            self.addCleanup(setattr, field, 'storage', field.storage)
            field.storage = tmp_storage
        from vehicles.test_helpers import make_vehicle
        self.owner = User.objects.create_user('own', password='pw-12345-x')
        self.stranger = User.objects.create_user('str', password='pw-12345-x')
        self.vehicle = make_vehicle(self.owner)

    def post(self, user):
        self.client.force_authenticate(user)
        return self.client.post('/api/v1/media/', {
            'file': png(), 'purpose': 'vehicle', 'target_id': str(self.vehicle.pk),
        }, format='multipart')

    def test_owner_adds_several_pictures_and_they_show_on_the_vehicle(self):
        for _ in range(3):
            self.assertEqual(self.post(self.owner).status_code, 201)
        data = self.client.get(f'/api/v1/vehicles/{self.vehicle.pk}/').json()
        self.assertEqual(len(data['photos']), 3)
        self.assertIn('/media/vehicles/', data['photo_url'])

    def test_vehicle_picture_limit(self):
        for _ in range(8):
            self.assertEqual(self.post(self.owner).status_code, 201)
        self.assertEqual(self.post(self.owner).status_code, 400)

    def test_other_users_cannot_attach_or_list_vehicle_pictures(self):
        self.assertEqual(self.post(self.stranger).status_code, 404)
        self.post(self.owner)
        self.client.force_authenticate(self.stranger)
        r = self.client.get(f'/api/v1/media/?purpose=vehicle&target_id={self.vehicle.pk}')
        self.assertEqual(r.status_code, 404)
        self.client.force_authenticate(None)
        r = self.client.get(f'/api/v1/media/?purpose=vehicle&target_id={self.vehicle.pk}')
        self.assertEqual(r.status_code, 404)


def make_clip(seconds=2, size='320x240', codec='libx264', ext='mp4', gps=False):
    import os
    import subprocess
    path = os.path.join(TMP, f'clip-{seconds}-{codec}.{ext}')
    cmd = ['ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i',
           f'testsrc=duration={seconds}:size={size}:rate=10', '-c:v', codec, '-pix_fmt', 'yuv420p']
    if gps:
        cmd += ['-metadata', 'location=+00.3500+032.5800/', '-metadata', 'title=secret']
    subprocess.run(cmd + [path], check=True)
    with open(path, 'rb') as f:
        return SimpleUploadedFile('c.mp4', f.read(), content_type='video/mp4')


@override_settings(STORAGES=STORAGES, MEDIA_ROOT=TMP)
class VideoTests(PlacePhotoTests):
    def video(self, user, clip, target=None, purpose='place'):
        self.client.force_authenticate(user)
        return self.client.post('/api/v1/media/', {
            'file': clip, 'kind': 'video', 'purpose': purpose,
            'target_id': str(target or self.place.pk),
        }, format='multipart')

    def test_short_clip_accepted_metadata_stripped_and_pending(self):
        import subprocess
        res = self.video(self.user, make_clip(gps=True))
        self.assertEqual(res.status_code, 201, res.content)
        body = res.json()
        self.assertEqual((body['kind'], body['status']), ('video', 'pending'))
        m = Media.objects.get()
        tags = subprocess.run(
            ['ffprobe', '-v', 'error', '-show_format', m.file.path], capture_output=True, text=True).stdout
        self.assertNotIn('secret', tags)
        self.assertNotIn('location', tags)
        self.assertTrue(m.thumb.size > 0)

    def test_too_long_refused(self):
        res = self.video(self.user, make_clip(seconds=25))
        self.assertEqual(res.status_code, 400)
        self.assertIn('20 seconds', res.json()['detail'])

    def test_not_a_video_refused(self):
        junk = SimpleUploadedFile('c.mp4', b'not a video' * 100, content_type='video/mp4')
        self.assertEqual(self.video(self.user, junk).status_code, 400)

    def test_oversized_dimensions_refused(self):
        self.assertEqual(self.video(self.user, make_clip(size='2560x1440')).status_code, 400)

    def test_one_video_per_person_and_not_for_vehicles(self):
        self.assertEqual(self.video(self.user, make_clip()).status_code, 201)
        self.assertEqual(self.video(self.user, make_clip()).status_code, 400)
        # videos do not use up the picture allowance
        self.assertEqual(self.post(self.user).status_code, 201)
        res = self.video(self.user, make_clip(), purpose='vehicle')
        self.assertEqual(res.status_code, 404)

    def test_videos_do_not_count_as_place_photos(self):
        self.video(self.staff, make_clip())
        detail = self.client.get(f'/api/v1/places/{self.place.pk}/').json()
        self.assertEqual(detail['photo_count'], 0)

    def test_purge_old_report_videos(self):
        from datetime import timedelta
        from django.core.management import call_command
        from django.utils import timezone
        from places.models import RoadReport
        report = RoadReport.objects.create(
            kind='pothole', latitude=0.35, longitude=32.58, created_by=self.user,
            expires_at=timezone.now() + timedelta(days=5))
        self.assertEqual(self.video(self.user, make_clip(), target=report.pk, purpose='report').status_code, 201)
        Media.objects.update(created_at=timezone.now() - timedelta(days=40))
        call_command('purge_old_videos', stdout=io.StringIO())
        self.assertEqual(Media.objects.count(), 0)
