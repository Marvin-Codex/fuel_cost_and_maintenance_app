from django.urls import path

from .views import announcements, devices, inbox, mark_read, remove

urlpatterns = [
    path('devices/', devices, name='push-devices'),
    path('', inbox, name='notifications'),
    path('announcements/', announcements, name='announcements'),
    path('read/', mark_read, name='notifications-read'),
    path('<int:pk>/', remove, name='notification-remove'),
]
