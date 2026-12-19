from rest_framework import serializers

from .models import Category, Place, Review


class CategorySerializer(serializers.ModelSerializer):
    class Meta:
        model = Category
        fields = ['id', 'slug', 'name', 'icon', 'color', 'sort_order']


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

    class Meta:
        model = Place
        fields = [
            'id', 'category', 'category_name', 'category_icon', 'category_color',
            'name', 'description', 'latitude', 'longitude', 'address_text',
            'phone', 'whatsapp', 'email', 'hours',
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
    is_mine = serializers.SerializerMethodField()

    class Meta:
        model = Review
        fields = ['id', 'rating', 'text', 'author', 'is_mine', 'created_at', 'updated_at']
        read_only_fields = ['id', 'created_at', 'updated_at']

    def get_author(self, obj):
        return obj.user.get_full_name() or obj.user.get_username()

    def get_is_mine(self, obj):
        request = self.context.get('request')
        return bool(request and request.user.is_authenticated and obj.user_id == request.user.pk)
