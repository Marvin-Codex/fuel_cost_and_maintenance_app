from rest_framework.routers import DefaultRouter

from .views import CategoryViewSet, PlaceViewSet, ReviewViewSet, PlaceEditProposalViewSet, FlagViewSet, UserTrustViewSet, ReviewModerationViewSet

app_name = 'places'

router = DefaultRouter()
router.register(r'taxonomy', CategoryViewSet, basename='category')
router.register(r'places', PlaceViewSet, basename='place')
router.register(r'reviews', ReviewViewSet, basename='review')
router.register(r'proposals', PlaceEditProposalViewSet, basename='proposal')
router.register(r'flags', FlagViewSet, basename='flag')
router.register(r'trust', UserTrustViewSet, basename='usertrust')

urlpatterns = router.urls

# Add review moderation as a separate endpoint
from django.urls import path
urlpatterns += [
    path('reviews/<uuid:pk>/moderate/', ReviewModerationViewSet.as_view({'post': 'moderate'}), name='review-moderate'),
]