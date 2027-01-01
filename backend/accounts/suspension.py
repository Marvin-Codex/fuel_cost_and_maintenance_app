"""Account suspension: one exception, used by sign-in, token refresh and every API call."""
from rest_framework.exceptions import APIException


class AccountSuspended(APIException):
    status_code = 403
    default_code = 'account_suspended'
    default_detail = 'Your account is suspended.'

    def __init__(self, user):
        super().__init__(detail={
            'detail': user.suspension_message(), 'code': 'account_suspended',
            'until': None if user.suspended_indefinitely else user.suspended_until,
            'indefinite': user.suspended_indefinitely, 'reason': user.suspension_reason,
        })


def assert_not_suspended(user):
    if user is not None and user.is_suspended:
        raise AccountSuspended(user)
