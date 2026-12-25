from rest_framework.routers import DefaultRouter

from django.urls import path

from .views import SharedTripView, TripViewSet

app_name = 'trips'

router = DefaultRouter()
router.register('trips', TripViewSet, basename='trip')

urlpatterns = [
    path('shared-trips/<str:token>/', SharedTripView.as_view(), name='shared-trip'),
] + router.urls
