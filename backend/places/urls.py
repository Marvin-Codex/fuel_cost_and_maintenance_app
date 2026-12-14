from rest_framework.routers import DefaultRouter

from .views import CategoryViewSet, PlaceViewSet, ReviewViewSet, PlaceEditProposalViewSet, FlagViewSet

app_name = 'places'

router = DefaultRouter()
router.register(r'taxonomy', CategoryViewSet, basename='category')
router.register(r'places', PlaceViewSet, basename='place')
router.register(r'reviews', ReviewViewSet, basename='review')
router.register(r'proposals', PlaceEditProposalViewSet, basename='proposal')
router.register(r'flags', FlagViewSet, basename='flag')

urlpatterns = router.urls