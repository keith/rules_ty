from typing import TYPE_CHECKING, assert_type

if TYPE_CHECKING:
    from _codec import decompress
    from codec import decompress_text

    assert_type(decompress(b""), bytes)
    assert_type(decompress_text(b""), str)
