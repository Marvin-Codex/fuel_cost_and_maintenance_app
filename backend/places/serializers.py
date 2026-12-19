import uuid
from rest_framework import serializers
from places.models import (
    Category, Specialization, Place, Review, ReviewVote,
    FuelPriceReport, PlaceEditProposal, Flag, UserTrust, ModerationAction
)
from places.services.prices import compute_median_price
from accounts.serializers import UserSerializer


class CategorySerializer(serializers.ModelSerializer):
    class Meta:
        model = Category
        fields = ['id', 'name', 'icon', 'attribute_schema']


class SpecializationSerializer(serializers.ModelSerializer):
    category = CategorySerializer(read_only=True)

    class Meta:
        model = Specialization
        fields = ['id', 'category', 'name']


class PlaceSerializer(serializers.ModelSerializer):
    category = CategorySerializer(read_only=True)
    category_id = serializers.SlugRelatedField(
        queryset=Category.objects.all(),
        slug_field='id',
        write_only=True,
        required=False,
        source='category'
    )
    specializations = SpecializationSerializer(many=True, read_only=True)
    specialization_ids = serializers.ListField(
        child=serializers.CharField(),
        write_only=True,
        required=False
    )
    lat = serializers.FloatField(required=True)
    lng = serializers.FloatField(required=True)
    price_report = serializers.SerializerMethodField()
    distance = serializers.FloatField(read_only=True)  # Added by nearby endpoint

    class Meta:
        model = Place
        fields = [
            'id', 'name', 'description', 'category', 'category_id',
            'specializations', 'specialization_ids', 'lat', 'lng',
            'address_text', 'phone', 'whatsapp', 'email', 'hours', 'attributes',
            'source', 'status', 'verified', 'rating_avg', 'rating_count',
            'created_by', 'server_updated_at', 'deleted_at',
            'price_report', 'distance'
        ]
        read_only_fields = ['id', 'source', 'status', 'verified', 'rating_avg',
                           'rating_count', 'created_by', 'server_updated_at',
                           'deleted_at', 'distance']

    def create(self, validated_data):
        spec_ids = validated_data.pop('specialization_ids', [])

        # Assign user and client_id from request context
        request = self.context.get('request')
        if request and request.user and not validated_data.get('created_by'):
            validated_data['created_by'] = request.user

        place = Place.objects.create(**validated_data)

        if spec_ids:
            place.specializations.set(spec_ids)

        return place

    def get_price_report(self, obj):
        """Get current median fuel price for fuel category places"""
        if obj.category.id != 'fuel':
            return None

        median, count, updated_at = compute_median_price(obj, 'petrol')
        return {
            'median_price': float(median) if median else None,
            'price_count': count,
            'last_updated': updated_at,
        }


class PlaceNestedSerializer(serializers.ModelSerializer):
    category = CategorySerializer(read_only=True)
    distance = serializers.FloatField(read_only=True)  # Added by nearby endpoint

    class Meta:
        model = Place
        fields = ['id', 'name', 'category', 'lat', 'lng', 'rating_avg', 'verified', 'distance']
        read_only_fields = ['distance']


class ReviewSerializer(serializers.ModelSerializer):
    user = UserSerializer(read_only=True)

    class Meta:
        model = Review
        fields = [
            'id', 'place', 'user', 'rating', 'text',
            'visited_verified', 'status', 'server_updated_at'
        ]
        read_only_fields = ['status', 'visited_verified', 'user', 'place']


class ReviewCreateSerializer(serializers.ModelSerializer):
    class Meta:
        model = Review
        fields = ['rating', 'text', 'client_id']

    def create(self, validated_data):
        request = self.context.get('request')
        validated_data['user'] = request.user
        return super().create(validated_data)


class ReviewVoteSerializer(serializers.ModelSerializer):
    class Meta:
        model = ReviewVote
        fields = ['helpful']


class FuelPriceReportSerializer(serializers.ModelSerializer):
    class Meta:
        model = FuelPriceReport
        fields = ['fuel_type', 'price', 'currency', 'client_id']

    def create(self, validated_data):
        request = self.context.get('request')
        validated_data['reported_by'] = request.user
        return super().create(validated_data)


class PlaceEditProposalSerializer(serializers.ModelSerializer):
    proposed_by = UserSerializer(read_only=True)

    class Meta:
        model = PlaceEditProposal
        fields = [
            'id', 'place', 'proposed_by', 'changes', 'status',
            'reviewed_by', 'reviewed_at', 'reason', 'client_id', 'server_updated_at'
        ]
        read_only_fields = ['status', 'reviewed_by', 'reviewed_at', 'proposed_by']

    def create(self, validated_data):
        request = self.context.get('request')
        validated_data['proposed_by'] = request.user
        return super().create(validated_data)


class FlagSerializer(serializers.ModelSerializer):
    flagged_by = UserSerializer(read_only=True)

    class Meta:
        model = Flag
        fields = [
            'id', 'target_type', 'target_id', 'reason', 'note',
            'flagged_by', 'status', 'resolution_note', 'client_id', 'server_updated_at'
        ]
        read_only_fields = ['status', 'handled_by', 'handled_at', 'resolution_note', 'flagged_by']

    def create(self, validated_data):
        request = self.context.get('request')
        validated_data['flagged_by'] = request.user
        return super().create(validated_data)


class UserTrustSerializer(serializers.ModelSerializer):
    user = UserSerializer(read_only=True)

    class Meta:
        model = UserTrust
        fields = ['level', 'approved_count', 'rejected_count', 'upheld_flags_count']


class UserTrustDetailSerializer(UserTrustSerializer):
    """Extended serializer with user details for superadmin"""
    user = UserSerializer(read_only=True)
    level_display = serializers.CharField(source='get_level_display', read_only=True)

    class Meta(UserTrustSerializer.Meta):
        fields = ['id', 'user', 'level', 'level_display', 'approved_count', 'rejected_count', 'upheld_flags_count', 'suspended_until', 'updated_at']
