"""
Import places from OpenStreetMap via Overpass API.
Run: python manage.py import_osm --bbox min_lat,min_lng,max_lat,max_lng
"""
import json
import requests
from django.core.management.base import BaseCommand, CommandError
from django.db import transaction

from places.models import Category, Specialization, Place


class Command(BaseCommand):
    help = 'Import places from OpenStreetMap Overpass API'

    OSM_TAGS = {
        # Mechanics / repair
        'mechanic': [
            ('shop', 'car_repair'),
            ('shop', 'tyres'),
            ('amenity', 'car_wash'),
        ],
        # Fuel stations
        'fuel': [
            ('amenity', 'fuel'),
        ],
        # EV Charging
        'ev_charging': [
            ('amenity', 'charging_station'),
        ],
        # Battery swap (rare in OSM, using amenity=charging_station with specific tags)
        'battery_swap': [
            ('amenity', 'charging_station'),
        ],
        # Lodging
        'lodging': [
            ('tourism', 'hotel'),
            ('tourism', 'guest_house'),
            ('tourism', 'motel'),
            ('tourism', 'hostel'),
            ('tourism', 'camp_site'),
        ],
    }

    def add_arguments(self, parser):
        parser.add_argument(
            '--bbox',
            type=str,
            required=True,
            help='Bounding box: min_lat,min_lng,max_lat,max_lng'
        )
        parser.add_argument(
            '--dry-run',
            action='store_true',
            help='Parse but do not save to database'
        )

    def handle(self, *args, **options):
        bbox = options['bbox']
        dry_run = options['dry_run']

        try:
            min_lat, min_lng, max_lat, max_lng = map(float, bbox.split(','))
        except ValueError:
            raise CommandError('bbox must be min_lat,min_lng,max_lat,max_lng')

        self.stdout.write(f'Querying Overpass for bbox: {min_lat},{min_lng},{max_lat},{max_lng}')

        # Build Overpass query
        query_parts = []
        for cat_slug, tags in self.OSM_TAGS.items():
            for k, v in tags:
                query_parts.append(f'node["{k}"="{v}"]({min_lat},{min_lng},{max_lat},{max_lng});')
                query_parts.append(f'way["{k}"="{v}"]({min_lat},{min_lng},{max_lat},{max_lng});')

        query = f"""
        [out:json][timeout:60];
        (
            {' '.join(query_parts)}
        );
        out center;
        """

        self.stdout.write('Sending Overpass request...')
        resp = requests.post('https://overpass-api.de/api/interpreter', data={'data': query}, timeout=120)
        resp.raise_for_status()
        data = resp.json()

        elements = data.get('elements', [])
        self.stdout.write(f'Received {len(elements)} elements')

        # Ensure taxonomy exists
        self._ensure_taxonomy()

        # Process elements
        stats = {'created': 0, 'updated': 0, 'skipped': 0, 'errors': 0}
        for element in elements:
            try:
                result = self._process_element(element)
                if result == 'created':
                    stats['created'] += 1
                elif result == 'updated':
                    stats['updated'] += 1
                else:
                    stats['skipped'] += 1
            except Exception as e:
                stats['errors'] += 1
                self.stderr.write(f'Error processing element {element.get("id")}: {e}')

        if not dry_run:
            self.stdout.write(self.style.SUCCESS(
                f'Done: created={stats["created"]}, updated={stats["updated"]}, '
                f'skipped={stats["skipped"]}, errors={stats["errors"]}'
            ))
        else:
            self.stdout.write(f'Dry run: would create={stats["created"]}, update={stats["updated"]}')

    def _ensure_taxonomy(self):
        """Create Category and Specialization records if missing."""
        defaults = {
            'mechanic': {
                'name': 'Mechanic',
                'icon': 'wrench',
                'attribute_schema': {
                    'type': 'object',
                    'properties': {
                        'specialization': {'type': 'string'},
                        'offers_towing': {'type': 'boolean'},
                        'accepts_insurance': {'type': 'boolean'},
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
                        'access': {'type': 'string'},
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
                    }
                },
            },
        }

        for slug, info in defaults.items():
            cat, _ = Category.objects.get_or_create(id=slug, defaults=info)
            # Create basic specializations
            if slug == 'mechanic':
                for spec_name in ['Engine', 'Transmission', 'Electrical', 'Brakes', 'Suspension',
                                  'AC/Heating', 'Bodywork', 'Tires', 'Diagnostics', 'Hybrid/EV',
                                  'Heavy Duty', 'Motorcycle', 'Marine', 'Agricultural', 'Performance']:
                    Specialization.objects.get_or_create(category=cat, name=spec_name)
            elif slug == 'fuel':
                for spec_name in ['Petrol', 'Diesel', 'CNG', 'LPG', 'AdBlue']:
                    Specialization.objects.get_or_create(category=cat, name=spec_name)
            elif slug == 'ev_charging':
                for spec_name in ['CCS', 'CHAdeMO', 'Type 2', 'Tesla Supercharger', 'GB/T']:
                    Specialization.objects.get_or_create(category=cat, name=spec_name)
            elif slug == 'lodging':
                for spec_name in ['Hotel', 'Guest House', 'Motel', 'Hostel', 'Camping']:
                    Specialization.objects.get_or_create(category=cat, name=spec_name)

    def _process_element(self, element):
        """Convert OSM element to Place, return 'created'|'updated'|'skipped'."""
        osm_type = element.get('type')  # 'node' or 'way'
        osm_id = str(element.get('id'))
        tags = element.get('tags', {})

        if osm_type == 'node':
            lat = element.get('lat')
            lng = element.get('lon')
        elif osm_type == 'way' and 'center' in element:
            lat = element['center'].get('lat')
            lng = element['center'].get('lon')
        else:
            return 'skipped'

        if not lat or not lng:
            return 'skipped'

        # Determine category from tags
        category_slug = self._infer_category(tags)
        if not category_slug:
            return 'skipped'

        try:
            category = Category.objects.get(id=category_slug)
        except Category.DoesNotExist:
            return 'skipped'

        # Build name
        name = tags.get('name') or tags.get('brand') or category.name
        if not name:
            return 'skipped'

        # Build address
        addr_parts = []
        for key in ['addr:housenumber', 'addr:street', 'addr:city', 'addr:postcode', 'addr:country']:
            if tags.get(key):
                addr_parts.append(tags[key])
        address_text = ', '.join(addr_parts)

        # Attributes JSON
        attributes = self._extract_attributes(category_slug, tags)

        # Specializations
        spec_ids = self._infer_specializations(category_slug, tags)

        # Source + external_id for idempotency
        source = 'osm'
        external_id = f'{osm_type}/{osm_id}'

        # Import or update
        with transaction.atomic():
            place, created = Place.objects.update_or_create(
                source=source,
                external_id=external_id,
                defaults={
                    'category': category,
                    'name': name[:255],
                    'description': tags.get('description', '')[:500],
                    'lat': float(lat),
                    'lng': float(lng),
                    'address_text': address_text[:500],
                    'phone': tags.get('phone', '')[:50],
                    'whatsapp': tags.get('contact:whatsapp', '')[:50],
                    'email': tags.get('email', '')[:100],
                    'hours': self._parse_opening_hours(tags),
                    'attributes': attributes,
                    'status': Place.STATUS_APPROVED,  # OSM imports start approved
                    'verified': False,
                }
            )

            if spec_ids:
                place.specializations.set(spec_ids)

        return 'created' if created else 'updated'

    def _infer_category(self, tags):
        """Map OSM tags to our category slug."""
        for cat_slug, tag_pairs in self.OSM_TAGS.items():
            for k, v in tag_pairs:
                if tags.get(k) == v:
                    return cat_slug
        return None

    def _infer_specializations(self, category_slug, tags):
        """Return list of Specialization IDs matching tags."""
        if category_slug == 'mechanic':
            spec_map = {
                'engine': 'Engine', 'transmission': 'Transmission', 'electrical': 'Electrical',
                'brakes': 'Brakes', 'suspension': 'Suspension', 'ac': 'AC/Heating',
                'bodywork': 'Bodywork', 'tyre': 'Tires', 'diagnostics': 'Diagnostics',
                'hybrid': 'Hybrid/EV', 'heavy': 'Heavy Duty', 'motorcycle': 'Motorcycle',
            }
        elif category_slug == 'fuel':
            spec_map = {
                'petrol': 'Petrol', 'diesel': 'Diesel', 'cng': 'CNG', 'lpg': 'LPG', 'adblue': 'AdBlue',
            }
        elif category_slug == 'ev_charging':
            spec_map = {
                'ccs': 'CCS', 'chademo': 'CHAdeMO', 'type2': 'Type 2',
                'tesla': 'Tesla Supercharger', 'gbt': 'GB/T',
            }
        elif category_slug == 'lodging':
            spec_map = {
                'hotel': 'Hotel', 'guest_house': 'Guest House', 'motel': 'Motel',
                'hostel': 'Hostel', 'camp_site': 'Camping',
            }
        else:
            return []

        found = []
        for tag_key, spec_name in spec_map.items():
            if tags.get(tag_key) in ('yes', 'designated', 'true', '1'):
                try:
                    spec = Specialization.objects.get(category_id=category_slug, name=spec_name)
                    found.append(spec.id)
                except Specialization.DoesNotExist:
                    pass

        # Fallback: tourism type for lodging
        if category_slug == 'lodging' and tags.get('tourism'):
            tourism_type = tags['tourism']
            type_map = {'hotel': 'Hotel', 'guest_house': 'Guest House', 'motel': 'Motel',
                        'hostel': 'Hostel', 'camp_site': 'Camping'}
            if tourism_type in type_map:
                try:
                    spec = Specialization.objects.get(category_id='lodging', name=type_map[tourism_type])
                    if spec.id not in found:
                        found.append(spec.id)
                except Specialization.DoesNotExist:
                    pass

        return found

    def _extract_attributes(self, category_slug, tags):
        """Build attributes JSON for the place."""
        attrs = {}

        if category_slug == 'fuel':
            fuel_types = []
            for t in ['petrol', 'diesel', 'cng', 'lpg', 'adblue', 'hydrogen', 'e85', 'biodiesel']:
                if tags.get(f'fuel:{t}') in ('yes', 'designated'):
                    fuel_types.append(t)
            if fuel_types:
                attrs['fuel_types'] = fuel_types
            attrs['has_convenience_store'] = tags.get('shop') == 'convenience'
            attrs['has_car_wash'] = tags.get('car_wash') in ('yes', 'designated')

        elif category_slug == 'ev_charging':
            connectors = []
            for c in ['ccs', 'chademo', 'type2', 'tesla', 'gbt', 'type1', 'type3']:
                if tags.get(f'socket:{c}') in ('yes', '1', '2', '3', '4') or tags.get(f'connector:{c}'):
                    connectors.append(c.upper())
            if connectors:
                attrs['connector_types'] = connectors
            if tags.get('voltage'):
                attrs['voltage'] = tags['voltage']
            if tags.get('amperage'):
                attrs['amperage'] = tags['amperage']
            attrs['network'] = tags.get('operator', '')
            attrs['access'] = tags.get('access', '')

        elif category_slug == 'lodging':
            if tags.get('stars'):
                attrs['stars'] = int(tags['stars'])
            attrs['wifi'] = tags.get('internet_access') in ('wlan', 'yes')
            attrs['parking'] = tags.get('parking') in ('yes', 'surface', 'street')

        return attrs

    def _parse_opening_hours(self, tags):
        """Convert opening_hours tag to simple JSON."""
        oh = tags.get('opening_hours')
        if not oh:
            return {}
        return {'raw': oh}