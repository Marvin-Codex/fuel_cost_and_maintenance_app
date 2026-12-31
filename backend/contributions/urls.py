from django.urls import path

from . import views

app_name = 'contributions'

urlpatterns = [
    path('<str:kind>/<uuid:pk>/', views.detail, name='detail'),
    path('<str:kind>/<uuid:pk>/<str:action>/', views.switch, name='switch'),
    path('', views.mine, name='mine'),
    path('submissions/', views.submissions, name='submissions'),
    path('review/', views.review, name='review'),
    path('reason-templates/', views.reason_templates, name='reason-templates'),
]
