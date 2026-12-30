from django.urls import path

from .views import appeals, decide, queue

urlpatterns = [
    path('', appeals, name='appeals'),
    path('queue/', queue, name='appeals-queue'),
    path('<uuid:pk>/decide/', decide, name='appeals-decide'),
]
