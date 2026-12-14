"""
Seed the taxonomy (categories + specializations) and ReportTypeConfig.
Run: python manage.py seed_taxonomy
"""
from django.core.management.base import BaseCommand
from django.db import transaction

from places.models import Category, Specialization
from reports.models import ReportTypeConfig


class Command(BaseCommand):
    help = 'Seed taxonomy categories, specializations, and report type configs'

    def handle(self, *args, **options):
        with transaction.atomic():
            self._seed_categories()
            self._seed_report_types()

        self.stdout.write(self.style.SUCCESS('Taxonomy seeded successfully'))

    def _seed_categories(self):
        categories = {
            'mechanic': {
                'name': 'Mechanic',
                'icon': 'wrench',
                'attribute_schema': {
                    'type': 'object',
                    'properties': {
                        'specialization': {'type': 'string'},
                        'offers_towing': {'type': 'boolean'},
                        'accepts_insurance': {'type': 'boolean'},
                        'certified_brands': {'type': 'array', 'items': {'type': 'string'}},
                    }
                },
            },
            'fuel': {
                'name': 'Fuel Station',
                'icon': 'local_gas_station',
                'attribute_schema': {
                    'type': 'object',
                    'properties': {
                        'fuel_types': {'type': 'array', 'items': {'type': 'string'}},
                        'has_convenience_store': {'type': 'boolean'},
                        'has_car_wash': {'type': 'boolean'},
                        'has_ev_charging': {'type': 'boolean'},
                        'brand': {'type': 'string'},
                    }
                },
            },
            'ev_charging': {
                'name': 'EV Charging',
                'icon': 'ev_station',
                'attribute_schema': {
                    'type': 'object',
                    'properties': {
                        'connector_types': {'type': 'array', 'items': {'type': 'string'}},
                        'max_power_kw': {'type': 'number'},
                        'network': {'type': 'string'},
                        'access': {'type': 'string'},  # public, private, customers
                        'payment_methods': {'type': 'array', 'items': {'type': 'string'}},
                    }
                },
            },
            'battery_swap': {
                'name': 'Battery Swap',
                'icon': 'battery_charging_full',
                'attribute_schema': {
                    'type': 'object',
                    'properties': {
                        'battery_standard': {'type': 'string'},
                        'swap_time_minutes': {'type': 'number'},
                        'network': {'type': 'string'},
                    }
                },
            },
            'lodging': {
                'name': 'Lodging',
                'icon': 'hotel',
                'attribute_schema': {
                    'type': 'object',
                    'properties': {
                        'stars': {'type': 'integer', 'minimum': 1, 'maximum': 5},
                        'room_types': {'type': 'array', 'items': {'type': 'string'}},
                        'wifi': {'type': 'boolean'},
                        'parking': {'type': 'boolean'},
                        'breakfast': {'type': 'boolean'},
                        'pool': {'type': 'boolean'},
                    }
                },
            },
        }

        for slug, info in categories.items():
            cat, created = Category.objects.get_or_create(id=slug, defaults=info)
            if created:
                self.stdout.write(f'Created category: {cat.name}')
            else:
                self.stdout.write(f'Category exists: {cat.name}')

            # Add specializations per category
            if slug == 'mechanic':
                specs = [
                    'Engine', 'Transmission', 'Electrical', 'Brakes', 'Suspension',
                    'AC/Heating', 'Bodywork', 'Tires', 'Diagnostics', 'Hybrid/EV',
                    'Heavy Duty', 'Motorcycle', 'Marine', 'Agricultural', 'Performance',
                ]
            elif slug == 'fuel':
                specs = ['Petrol', 'Diesel', 'CNG', 'LPG', 'AdBlue', 'EV Charging', 'Hydrogen']
            elif slug == 'ev_charging':
                specs = ['CCS', 'CHAdeMO', 'Type 2', 'Tesla Supercharger', 'GB/T', 'Type 1']
            elif slug == 'battery_swap':
                specs = ['Nio', 'Gogoro', 'Ample', 'Custom Standard']
            elif slug == 'lodging':
                specs = ['Hotel', 'Guest House', 'Motel', 'Hostel', 'Camping', 'Resort', 'Boutique']
            else:
                specs = []

            from django.utils.text import slugify

            for spec_name in specs:
                spec_id = f"{slug}-{slugify(spec_name)}"
                spec, created = Specialization.objects.get_or_create(
                    category=cat,
                    name=spec_name,
                    defaults={'id': spec_id}
                )
                if created:
                    self.stdout.write(f'  Created specialization: {spec_name}')

    def _seed_report_types(self):
        report_types = [
            ('danger', 'Danger / General Hazard', 168),      # 7 days
            ('accident', 'Accident', 6),                      # 6 hours
            ('traffic', 'Traffic Congestion', 3),             # 3 hours
            ('roadwork', 'Roadwork / Construction', 720),     # 30 days
            ('closure', 'Road Closure', 24),                  # 24 hours
            ('flood', 'Flooding', 24),                        # 24 hours
            ('police', 'Police Activity', 6),                 # 6 hours
            ('hazard', 'Road Hazard (debris, pothole, etc.)', 6),  # 6 hours
        ]

        for type_key, name, ttl_hours in report_types:
            obj, created = ReportTypeConfig.objects.get_or_create(
                type_key=type_key,
                defaults={
                    'name': name,
                    'default_ttl_hours': ttl_hours,
                    'icon': type_key,
                }
            )
            if created:
                self.stdout.write(f'Created report type: {name} ({ttl_hours}h)')
            else:
                self.stdout.write(f'Report type exists: {name}')