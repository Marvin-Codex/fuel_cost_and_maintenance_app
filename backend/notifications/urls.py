from django.urls import path

from .views import devices, inbox, mark_read, remove

urlpatterns = [
    path('devices/', devices, name='push-devices'),
    path('', inbox, name='notifications'),
    path('read/', mark_read, name='notifications-read'),
    path('<int:pk>/', remove, name='notification-remove'),
]
