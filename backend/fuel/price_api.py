from rest_framework import mixins, serializers, viewsets
from rest_framework.decorators import action
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response

from .models import FuelPrice


class FuelPriceSerializer(serializers.ModelSerializer):
    class Meta:
        model = FuelPrice
        fields = ['id', 'fuel_type', 'price_per_litre', 'effective_from', 'created_at']
        read_only_fields = ['id', 'created_at']
        extra_kwargs = {'effective_from': {'required': False}}


class FuelPriceViewSet(mixins.CreateModelMixin, mixins.ListModelMixin,
                       viewsets.GenericViewSet):
    """Price history per fuel type. Append-only: setting a price never edits the past."""
    serializer_class = FuelPriceSerializer
    permission_classes = [IsAuthenticated]
    pagination_class = None

    def get_queryset(self):
        qs = FuelPrice.objects.filter(owner=self.request.user)
        fuel_type = self.request.query_params.get('fuel_type')
        return qs.filter(fuel_type=fuel_type) if fuel_type else qs

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        latest = FuelPrice.objects.filter(
            owner=request.user, fuel_type=data['fuel_type']
        ).first()
        if (latest and latest.price_per_litre == data['price_per_litre']
                and 'effective_from' not in data):
            return Response(self.get_serializer(latest).data)  # unchanged: no new row
        row = serializer.save(owner=request.user)
        return Response(self.get_serializer(row).data, status=201)

    @action(detail=False, methods=['get'])
    def current(self, request):
        """Latest price for each fuel type: {"petrol": {...}, "diesel": {...}}."""
        out = {}
        for row in self.get_queryset():
            out.setdefault(row.fuel_type, self.get_serializer(row).data)
        return Response(out)
