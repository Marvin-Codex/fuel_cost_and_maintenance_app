from .base import Adapter, Result
from .jsonlines import JsonLinesAdapter

# name -> adapter class. Adding a tracker model = one new file here plus one line below.
ADAPTERS = {
    JsonLinesAdapter.name: JsonLinesAdapter,
}

__all__ = ['ADAPTERS', 'Adapter', 'Result']
