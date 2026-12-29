from django.urls import path

from .views import AvatarView, MediaDetailView

app_name = 'gallery'

urlpatterns = [
    path('media/avatar/', AvatarView.as_view(), name='avatar'),
    path('media/<uuid:pk>/', MediaDetailView.as_view(), name='media-detail'),
]
