from django.core.management.base import BaseCommand

from places.models import Category, Place, Specialization

CATEGORIES = [
    ('mechanic', 'Mechanic / garage', 'build', '#0C5B55'),
    ('fuel_station', 'Fuel station', 'local_gas_station', '#C2410C'),
    ('ev_charging', 'EV charging', 'ev_station', '#2563EB'),
    ('battery_swap', 'Battery swap', 'battery_charging_full', '#7C3AED'),
    ('tyre_shop', 'Tyre shop', 'tire_repair', '#475569'),
    ('car_wash', 'Car wash', 'local_car_wash', '#0891B2'),
    ('parking', 'Parking', 'local_parking', '#64748B'),
    ('rest_stop', 'Rest stop / lodging', 'hotel', '#9333EA'),
]

SPECIALIZATIONS = [
    ('engine', 'Engine & overhaul'), ('electrical', 'Auto electrical'), ('tyres', 'Tyres & alignment'),
    ('brakes', 'Brakes'), ('suspension', 'Suspension'), ('gearbox', 'Gearbox & clutch'),
    ('ac', 'Air conditioning'), ('body_work', 'Body work & paint'), ('diagnostics', 'Computer diagnostics'),
    ('hybrid_ev', 'Hybrid & electric'), ('diesel', 'Diesel & fuel injection'), ('trucks', 'Trucks & heavy vehicles'),
]

DEMO = [  # Kampala, for local testing only (--demo)
    ('mechanic', 'Demo Garage Ntinda', 0.3476, 32.6168),
    ('fuel_station', 'Demo Fuel Station Kampala Rd', 0.3163, 32.5822),
    ('ev_charging', 'Demo EV Charger Acacia Mall', 0.3354, 32.5961),
]


class Command(BaseCommand):
    help = 'Create (idempotently) the default place categories. --demo adds a few sample places.'

    def add_arguments(self, parser):
        parser.add_argument('--demo', action='store_true')

    def handle(self, *args, **opts):
        for order, (slug, name, icon, color) in enumerate(CATEGORIES):
            Category.objects.update_or_create(
                slug=slug, defaults={'name': name, 'icon': icon, 'color': color, 'sort_order': order}
            )
        for order, (slug, name) in enumerate(SPECIALIZATIONS):
            Specialization.objects.update_or_create(slug=slug, defaults={'name': name, 'sort_order': order})
        say = self.stdout.write if opts['verbosity'] > 0 else (lambda *_: None)
        say(f'{len(CATEGORIES)} categories ready.')
        if opts['demo']:
            for slug, name, lat, lng in DEMO:
                Place.objects.get_or_create(
                    name=name, category=Category.objects.get(slug=slug),
                    defaults={'latitude': lat, 'longitude': lng, 'status': Place.Status.APPROVED},
                )
            say(f'{len(DEMO)} demo places ready.')
