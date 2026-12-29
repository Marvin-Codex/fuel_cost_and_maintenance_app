from django.urls import path

from .views import (
    AvatarView, MediaDetailView, MediaListCreateView, MediaReviewView, PendingMediaView,
)

app_name = 'gallery'

urlpatterns = [
    path('media/avatar/', AvatarView.as_view(), name='avatar'),
    path('media/', MediaListCreateView.as_view(), name='media-list'),
    path('media/pending/', PendingMediaView.as_view(), name='media-pending'),
    path('media/<uuid:pk>/review/', MediaReviewView.as_view(), name='media-review'),
    path('media/<uuid:pk>/', MediaDetailView.as_view(), name='media-detail'),
]
