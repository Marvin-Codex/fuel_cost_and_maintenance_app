"""Search / sort / page helpers shared by the moderation queues, so they all answer alike:
{count, page, pages, page_size, results}."""
import math

from rest_framework.pagination import PageNumberPagination
from rest_framework.response import Response


def _int(value, default, low, high):
    try:
        return max(low, min(high, int(value)))
    except (TypeError, ValueError):
        return default


def page_of(request, rows, *, size=20, maximum=50):
    """Slices a list (or queryset) by ?page= and ?page_size=."""
    p = request.query_params
    page_size = _int(p.get('page_size'), size, 1, maximum)
    count = len(rows) if isinstance(rows, list) else rows.count()
    pages = max(1, math.ceil(count / page_size))
    page = _int(p.get('page'), 1, 1, pages)
    window = rows[(page - 1) * page_size: page * page_size]
    return {'count': count, 'page': page, 'pages': pages, 'page_size': page_size}, list(window)


def matches(query, *fields):
    """Case-insensitive 'every word appears somewhere' test over the given strings."""
    words = [w for w in (query or '').lower().split() if w]
    haystack = ' '.join(str(f or '') for f in fields).lower()
    return all(w in haystack for w in words)


class ModerationPagination(PageNumberPagination):
    page_size = 20
    page_size_query_param = 'page_size'
    max_page_size = 50

    def get_paginated_response(self, data):
        size = self.get_page_size(self.request)
        return Response({
            'count': self.page.paginator.count, 'page': self.page.number,
            'pages': self.page.paginator.num_pages, 'page_size': size,
            'next': self.get_next_link(), 'previous': self.get_previous_link(), 'results': data,
        })


def paged_response(meta, results, **extra):
    return Response({**meta, 'results': results, **extra})
