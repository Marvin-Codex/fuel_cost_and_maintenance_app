from django.db import transaction
from django.utils import timezone
from django.utils.text import slugify
from rest_framework import serializers
from rest_framework_simplejwt.serializers import TokenObtainPairSerializer

from .models import User
from access.models import Plan as AccessPlan
from access.models import Workspace


class UserSerializer(serializers.ModelSerializer):
    avatar_url = serializers.SerializerMethodField()

    class Meta:
        model = User
        fields = [
            'id', 'username', 'email', 'first_name', 'last_name', 'is_superuser', 'date_joined',
            'avatar_url', 'must_change_password',
        ]
        read_only_fields = fields

    def get_avatar_url(self, obj):
        request = self.context.get('request')
        if request is None:
            return None
        from gallery.views import avatar_url
        return avatar_url(request, obj)


class ProfileUpdateSerializer(serializers.ModelSerializer):
    """What a user may change about themselves. The username and rights are not editable here."""

    first_name = serializers.CharField(max_length=150, required=False, allow_blank=True)
    last_name = serializers.CharField(max_length=150, required=False, allow_blank=True)
    email = serializers.EmailField(required=False, allow_blank=True)

    class Meta:
        model = User
        fields = ['first_name', 'last_name', 'email']

    def validate_email(self, value):
        value = value.strip()
        if value and User.objects.filter(email__iexact=value).exclude(pk=self.instance.pk).exists():
            raise serializers.ValidationError('That email is already used by another account.')
        return value


class PasswordChangeSerializer(serializers.Serializer):
    current_password = serializers.CharField(write_only=True)
    new_password = serializers.CharField(write_only=True, min_length=8)

    def validate_current_password(self, value):
        if not self.context['request'].user.check_password(value):
            raise serializers.ValidationError('Your current password is incorrect.')
        return value

    def validate(self, attrs):
        from django.contrib.auth.password_validation import validate_password
        from django.core.exceptions import ValidationError as DjangoValidationError

        user = self.context['request'].user
        try:
            validate_password(attrs['new_password'], user)
        except DjangoValidationError as exc:
            raise serializers.ValidationError({'new_password': list(exc.messages)})
        if attrs['new_password'] == attrs['current_password']:
            raise serializers.ValidationError(
                {'new_password': 'Choose a password different from the current one.'}
            )
        return attrs


class AccessPlanSerializer(serializers.ModelSerializer):
    features = serializers.SerializerMethodField()
    contact_sales = serializers.SerializerMethodField()

    class Meta:
        model = AccessPlan
        fields = ['id', 'key', 'name', 'kind', 'description', 'limits', 'features', 'contact_sales']
        read_only_fields = fields

    def get_contact_sales(self, plan):
        return bool((plan.price_config or {}).get('contact_sales'))

    def get_features(self, plan):
        return list(plan.entitlements.values_list('code', flat=True))


class PublicWorkspaceSerializer(serializers.ModelSerializer):
    class Meta:
        model = Workspace
        fields = ['id', 'name', 'kind']
        read_only_fields = fields


class RegisterSerializer(serializers.ModelSerializer):
    """User registration with an optional organization/package selection.

    ``account_type`` is ``personal`` (default) or ``organization``. Organization
    registrations either join an existing organization (``organization_id``,
    default role: driver) or create a new one (``organization_name`` + a
    required ``plan_id`` package; the creator becomes the owner and receives a
    one-year subscription).
    """

    password = serializers.CharField(write_only=True, min_length=8)
    account_type = serializers.ChoiceField(
        choices=['personal', 'organization'], default='personal'
    )
    organization_id = serializers.UUIDField(required=False, allow_null=True)
    organization_name = serializers.CharField(
        required=False, allow_blank=True, max_length=150
    )
    # New clients submit an access.Plan integer ID; legacy clients may submit
    # an accounts.Plan UUID while older installations are being migrated.
    plan_id = serializers.CharField(required=False, allow_blank=True, allow_null=True)
    organization = serializers.SerializerMethodField()
    # Required: nobody registers without agreeing to the Terms, Privacy Policy and Community Guidelines.
    accept_terms = serializers.BooleanField(write_only=True)

    class Meta:
        model = User
        fields = [
            'username', 'email', 'password',
            'account_type', 'organization_id', 'organization_name', 'plan_id',
            'organization', 'accept_terms',
        ]

    def validate_accept_terms(self, value):
        if value is not True:
            raise serializers.ValidationError('You must accept the Terms of Service, Privacy Policy and Community Guidelines to create an account.')
        return value

    @staticmethod
    def _access_plan_for(value, kinds=None):
        if value is None or value == '':
            return None
        filters = {'is_public': True, 'is_active': True}
        if kinds:
            filters['kind__in'] = kinds
        try:
            return AccessPlan.objects.filter(pk=int(value), **filters).first()
        except (TypeError, ValueError):
            legacy_plan = Plan.objects.filter(pk=value, is_active=True).first()
            if legacy_plan:
                access_plan = AccessPlan.objects.filter(
                    key=legacy_plan.slug, is_public=True, is_active=True,
                ).first()
                if access_plan and kinds and access_plan.kind not in kinds:
                    return None
                return access_plan
        return None

    def validate(self, attrs):
        account_type = attrs.get('account_type', 'personal')
        organization_id = attrs.get('organization_id')
        organization_name = (attrs.get('organization_name') or '').strip()
        plan_id = attrs.get('plan_id')

        if account_type == 'personal':
            if organization_id or organization_name:
                raise serializers.ValidationError(
                    'Personal accounts cannot include organization details.'
                )
            if plan_id and not self._access_plan_for(plan_id, kinds=['personal']):
                if not Plan.objects.filter(pk=plan_id, is_active=True).exists():
                    raise serializers.ValidationError(
                        {'plan_id': 'Selected personal package is not available.'}
                    )
            return attrs

        if organization_id and organization_name:
            raise serializers.ValidationError(
                'Choose an existing organization or provide a new organization '
                'name — not both.'
            )
        if not organization_id and not organization_name:
            raise serializers.ValidationError(
                'Select an existing organization or provide a name for a new one.'
            )

        if organization_id:
            if not Workspace.objects.filter(
                pk=organization_id, kind='organization', is_active=True,
            ).exists():
                raise serializers.ValidationError(
                    {'organization_id': 'Organization not found.'}
                )
            if plan_id:
                raise serializers.ValidationError(
                    {'plan_id': 'Package selection applies when creating a new '
                                'organization.'}
                )
        else:
            if len(organization_name) < 2:
                raise serializers.ValidationError(
                    {'organization_name': 'Organization name must be at least '
                                          '2 characters.'}
                )
            if plan_id and not self._access_plan_for(
                plan_id, kinds=['group', 'organization']
            ):
                raise serializers.ValidationError(
                    {'plan_id': 'Selected package is not available.'}
                )

        attrs['organization_name'] = organization_name
        return attrs

    @transaction.atomic
    def create(self, validated_data):
        account_type = validated_data.pop('account_type', 'personal')
        organization_id = validated_data.pop('organization_id', None)
        organization_name = validated_data.pop('organization_name', '') or ''
        plan_id = validated_data.pop('plan_id', None)
        validated_data.pop('accept_terms', None)

        from django.utils import timezone
        from .legal import LEGAL_VERSION
        user = User.objects.create_user(
            **validated_data, terms_version=LEGAL_VERSION, terms_accepted_at=timezone.now(),
        )
        self._created_organization = None

        # The access post_save signal creates the personal workspace.
        from access.models import Membership as WsMembership
        from access.models import Workspace as Ws
        from access.services import add_member, create_personal_workspace

        personal_membership = WsMembership.objects.filter(
            user=user, workspace__kind='personal', is_active=True,
        ).select_related('workspace').first()
        self._created_workspace = personal_membership

        if account_type != 'organization':
            # A paid package is never self-assigned at sign-up: the account starts on the free
            # package and the customer upgrades from Billing (the chosen plan is only a hint).
            if not personal_membership:
                # Fallback: the post_save signal (bootstrap_user) should have
                # created a personal workspace + owner membership. If it didn't
                # (e.g. seed data wasn't ready yet), create one now so the user
                # is never left without a workspace of their own.
                create_personal_workspace(user)
            return user

        if organization_id:
            workspace = Ws.objects.get(
                pk=organization_id, kind='organization', is_active=True,
            )
            membership = add_member(workspace, user, 'staff')
        else:
            # Starts on the default package; paid packages are bought through Billing.
            access_plan = AccessPlan.objects.filter(is_default=True, is_active=True).first()
            if access_plan is None:
                raise serializers.ValidationError(
                    {'plan_id': 'No default package is configured.'}
                )
            workspace = Ws.objects.create(
                name=organization_name, kind='organization', plan=access_plan,
            )
            membership = add_member(workspace, user, 'owner')

        self._created_organization = (workspace, membership)
        return user

    def get_organization(self, user):
        created = getattr(self, '_created_organization', None)
        if not created:
            return None
        workspace, membership = created
        return {
            'id': str(workspace.pk),
            'name': workspace.name,
            'slug': slugify(workspace.name)[:140],
            'role': membership.role.key if membership else None,
        }


class LoginSerializer(TokenObtainPairSerializer):
    """JWT token pair plus the authenticated user payload.

    Kept in sync with the web frontend contract in
    frontend/fuelmaintenance/src/api/auth.js — response must include
    `access`/`refresh` (SimpleJWT provides both).
    """

    def validate(self, attrs):
        data = super().validate(attrs)
        from .suspension import assert_not_suspended
        assert_not_suspended(self.user)
        from .sessions import start_session, token_pair

        session = start_session(self.user, self.context.get('request'))
        data.update(token_pair(self.user, session))
        data['user'] = UserSerializer(self.user, context=self.context).data
        return data
