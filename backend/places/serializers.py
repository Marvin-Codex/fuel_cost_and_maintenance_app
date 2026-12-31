from rest_framework import serializers

from .models import AuditLog, Category, Flag, FuelPrice, Place, PlaceEdit, Review, RoadReport, Specialization


class CategorySerializer(serializers.ModelSerializer):
    class Meta:
        model = Category
        fields = ['id', 'slug', 'name', 'icon', 'color', 'sort_order']


class SpecializationSerializer(serializers.ModelSerializer):
    class Meta:
        model = Specialization
        fields = ['slug', 'name']


class PlaceSerializer(serializers.ModelSerializer):
    category = serializers.SlugRelatedField(
        slug_field='slug', queryset=Category.objects.filter(is_active=True)
    )
    category_name = serializers.CharField(source='category.name', read_only=True)
    category_icon = serializers.CharField(source='category.icon', read_only=True)
    category_color = serializers.CharField(source='category.color', read_only=True)
    distance_m = serializers.SerializerMethodField()
    my_review = serializers.SerializerMethodField()
    submitted_by = serializers.SerializerMethodField()
    specializations = serializers.SlugRelatedField(
        slug_field='slug', many=True, required=False,
        queryset=Specialization.objects.filter(is_active=True),
    )
    fuel_prices = serializers.SerializerMethodField()
    photo_count = serializers.SerializerMethodField()
    cover_url = serializers.SerializerMethodField()

    class Meta:
        model = Place
        fields = [
            'id', 'category', 'category_name', 'category_icon', 'category_color',
            'name', 'description', 'latitude', 'longitude', 'address_text',
            'phone', 'whatsapp', 'email', 'hours', 'specializations', 'fuel_prices',
            'photo_count', 'cover_url',
            'status', 'verified', 'rating_avg', 'rating_count',
            'distance_m', 'my_review', 'submitted_by', 'created_at', 'updated_at',
        ]
        read_only_fields = [
            'id', 'status', 'verified', 'rating_avg', 'rating_count', 'created_at', 'updated_at',
        ]

    def get_distance_m(self, obj):
        d = getattr(obj, 'distance_m', None)
        return None if d is None else round(d)

    def get_submitted_by(self, obj):
        """Who submitted it: moderators only. Everyone else gets null, never a username."""
        request = self.context.get('request')
        user = getattr(request, 'user', None)
        if not (user and user.is_authenticated and (user.is_staff or user.is_superuser)):
            return None
        return obj.created_by.get_username() if obj.created_by_id else None

    def _photos(self, obj):
        return (self.context.get('photos') or {}).get(str(obj.pk), {})

    def get_photo_count(self, obj):
        return self._photos(obj).get('count', 0)

    def get_cover_url(self, obj):
        return self._photos(obj).get('cover')

    def get_fuel_prices(self, obj):
        return (self.context.get('fuel_prices') or {}).get(obj.pk, [])

    def get_my_review(self, obj):
        mine = self.context.get('my_reviews')
        if mine is None:
            return None
        return mine.get(obj.pk)

    def validate_hours(self, value):
        if not isinstance(value, dict):
            raise serializers.ValidationError('Hours must be an object, e.g. {"mon": "08:00-18:00"}.')
        return value


class ReviewSerializer(serializers.ModelSerializer):
    author = serializers.SerializerMethodField()
    author_avatar = serializers.SerializerMethodField()
    is_mine = serializers.SerializerMethodField()

    class Meta:
        model = Review
        fields = ['id', 'rating', 'text', 'author', 'author_avatar', 'is_mine', 'created_at', 'updated_at']
        read_only_fields = ['id', 'created_at', 'updated_at']

    def get_author(self, obj):
        return obj.user.get_full_name() or obj.user.get_username()

    def get_author_avatar(self, obj):
        # Approved profile picture thumbnail, or None (clients then show the name's initials).
        from gallery.views import avatar_url
        return avatar_url(self.context.get('request'), obj.user)

    def get_is_mine(self, obj):
        request = self.context.get('request')
        return bool(request and request.user.is_authenticated and obj.user_id == request.user.pk)


class RoadReportSerializer(serializers.ModelSerializer):
    kind_label = serializers.CharField(source='get_kind_display', read_only=True)
    distance_m = serializers.SerializerMethodField()
    my_vote = serializers.SerializerMethodField()
    is_mine = serializers.SerializerMethodField()
    submitted_by = serializers.SerializerMethodField()
    zone_radius_m = serializers.SerializerMethodField()

    class Meta:
        model = RoadReport
        fields = [
            'id', 'kind', 'kind_label', 'note', 'latitude', 'longitude', 'status',
            'confirm_count', 'clear_count', 'distance_m', 'my_vote', 'is_mine', 'submitted_by',
            'created_at', 'expires_at', 'zone_radius_m',
        ]
        read_only_fields = [
            'id', 'status', 'confirm_count', 'clear_count', 'created_at', 'expires_at',
        ]

    def get_zone_radius_m(self, obj):
        return RoadReport.ZONE_RADIUS_M.get(obj.kind)

    def get_distance_m(self, obj):
        d = getattr(obj, 'distance_m', None)
        return None if d is None else round(d)

    def get_my_vote(self, obj):
        return (self.context.get('my_votes') or {}).get(obj.pk)

    def get_is_mine(self, obj):
        user = getattr(self.context.get('request'), 'user', None)
        return bool(user and user.is_authenticated and obj.created_by_id == user.pk)

    def get_submitted_by(self, obj):
        """Moderators only; everyone else gets null."""
        user = getattr(self.context.get('request'), 'user', None)
        if not (user and user.is_authenticated and (user.is_staff or user.is_superuser)):
            return None
        return obj.created_by.get_username() if obj.created_by_id else None

    def validate_note(self, value):
        return value.strip()


class FlagCreateSerializer(serializers.Serializer):
    target_type = serializers.ChoiceField(choices=Flag.TargetType.choices)
    target_id = serializers.UUIDField()
    reason = serializers.ChoiceField(choices=Flag.Reason.choices)
    note = serializers.CharField(max_length=280, required=False, allow_blank=True, default='')

    def validate_note(self, value):
        return value.strip()


class FlagSerializer(serializers.ModelSerializer):
    """Moderator view of a flag, with enough of the target to decide without opening it."""

    reported_by = serializers.CharField(source='created_by.username', read_only=True)
    reason_label = serializers.CharField(source='get_reason_display', read_only=True)
    target = serializers.SerializerMethodField()
    flag_count = serializers.SerializerMethodField()

    class Meta:
        model = Flag
        fields = ['id', 'target_type', 'target_id', 'reason', 'reason_label', 'note', 'status',
                  'reported_by', 'target', 'flag_count', 'created_at', 'resolved_at']

    def get_target(self, obj):
        from . import moderation
        t = moderation.get_target(obj.target_type, obj.target_id)
        if t is None:
            return {'exists': False}
        out = {'exists': True, 'label': moderation.label_for(t)}
        if isinstance(t, Place):
            out.update(status=t.status, description=t.description, address_text=t.address_text)
        elif isinstance(t, Review):
            out.update(status=t.status, text=t.text, place_id=str(t.place_id))
        elif isinstance(t, RoadReport):
            out.update(status=t.status, note=t.note)
        return out

    def get_flag_count(self, obj):
        counts = self.context.get('open_counts') or {}
        return counts.get((obj.target_type, obj.target_id), 1)


class AuditLogSerializer(serializers.ModelSerializer):
    class Meta:
        model = AuditLog
        fields = ['id', 'actor_name', 'action', 'target_type', 'target_id', 'target_label', 'detail', 'created_at']


class FuelPriceCreateSerializer(serializers.Serializer):
    fuel_type = serializers.ChoiceField(choices=FuelPrice.FuelType.choices)
    price_ugx = serializers.IntegerField(min_value=FuelPrice.MIN_UGX, max_value=FuelPrice.MAX_UGX)


class PlaceEditSerializer(serializers.ModelSerializer):
    """Moderator view of a proposal: the place as it is now next to what is being proposed."""

    place_name = serializers.CharField(source='place.name', read_only=True)
    proposed_by_name = serializers.CharField(source='proposed_by.username', read_only=True)
    current = serializers.SerializerMethodField()

    class Meta:
        model = PlaceEdit
        fields = ['id', 'place', 'place_name', 'proposed_by_name', 'changes', 'current', 'note',
                  'status', 'created_at', 'reviewed_at']

    def get_current(self, obj):
        from .moderation import snapshot_fields
        return snapshot_fields(obj.place, obj.changes.keys())
