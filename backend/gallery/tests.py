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
