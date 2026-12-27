from django.urls import path

from .views import devices

urlpatterns = [path('devices/', devices, name='push-devices')]
