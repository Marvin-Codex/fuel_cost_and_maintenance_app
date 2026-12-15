from django.core.management.base import BaseCommand
from django.contrib.auth.models import Group, Permission
from django.contrib.contenttypes.models import ContentType
from places.models import Place, Category, Specialization, Review, Flag
from reports.models import Report

class Command(BaseCommand):
    help = 'Create map permission groups'

    def handle(self, *args, **options):
        # Create groups
        curators, _ = Group.objects.get_or_create(name='Map Curators')
        moderators, _ = Group.objects.get_or_create(name='Map Moderators')

        # Map permissions (Place/Category/Spec/Report/Flag)
        # We assign generic add/change/delete permissions for the content types
        # so these groups can function in the Django admin and via custom logic.

        content_types = [
            ContentType.objects.get_for_model(Place),
            ContentType.objects.get_for_model(Category),
            ContentType.objects.get_for_model(Specialization),
            ContentType.objects.get_for_model(Review),
            ContentType.objects.get_for_model(Flag),
            ContentType.objects.get_for_model(Report),
        ]

        # Curators can manage taxonomy
        for ct in [ContentType.objects.get_for_model(Category), ContentType.objects.get_for_model(Specialization)]:
            perms = Permission.objects.filter(content_type=ct)
            curators.permissions.add(*perms)

        self.stdout.write(self.style.SUCCESS('Created Map Curators group'))

        # Moderators can manage content (Place, Review, Flag, Report)
        for ct in content_types:
            perms = Permission.objects.filter(content_type=ct)
            moderators.permissions.add(*perms)

        self.stdout.write(self.style.SUCCESS('Created Map Moderators group'))
