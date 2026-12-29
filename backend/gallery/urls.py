from django.urls import path, re_path

from .views import AvatarView, MediaDetailView, serve_public_file

app_name = 'gallery'

urlpatterns = [
    path('media/avatar/', AvatarView.as_view(), name='avatar'),
    path('media/<uuid:pk>/', MediaDetailView.as_view(), name='media-detail'),
    # Only used when no object storage is configured (local development / small installs).
    re_path(r'^media/files/(?P<path>public/.+)$', serve_public_file, name='file'),
]
