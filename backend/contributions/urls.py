from django.urls import path

from . import views

app_name = 'contributions'

urlpatterns = [
    path('', views.mine, name='mine'),
    path('submissions/', views.submissions, name='submissions'),
    path('review/', views.review, name='review'),
    path('reason-templates/', views.reason_templates, name='reason-templates'),
]
