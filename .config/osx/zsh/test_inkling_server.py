"""Run with the Inkling virtualenv's Python."""

from types import SimpleNamespace
from unittest.mock import patch

from mlx_lm.generate import TextStateMachine

import inkling_server as inkling


def test_stream():
    from mlx_lm.utils import load_tokenizer

    model = "barozp/Inkling-2-Mini-Uncensored-MLX-3bit"
    tokenizer = inkling.configure_tokenizer(load_tokenizer(model))
    state = TextStateMachine.from_tokenizer(tokenizer).reader()
    wire = (
        '<|message_model|><|content_thinking|>calculation<|end_message|>'
        '<|message_model|>lookup<|content_invoke_tool_json|>'
        '{"name":"lookup","args":{"id":42}}<|end_message|>'
        '<|message_model|><|content_text|>42<|end_message|>'
    )
    delta = TextStateMachine.Delta()
    for char in wire:
        delta += state.feed(char)
    delta += state.finish()
    assert (delta.reasoning, delta.content) == ("calculation", "42")
    assert len(delta.tool_calls) == 1
    assert tokenizer.tool_parser(delta.tool_calls[0], [{"function": {"name": "lookup"}}]) == {
        "name": "lookup", "arguments": {"id": 42},
    }


def test_effort():
    handler = SimpleNamespace(body={"reasoning_effort": "high"}, chat_template_kwargs=None)
    with patch.object(inkling, "handle_chat", lambda h: h.chat_template_kwargs):
        assert inkling.inkling_chat(handler) == {"reasoning_effort": "high"}
        handler.chat_template_kwargs = {"reasoning_effort": "none"}
        assert inkling.inkling_chat(handler) == {"reasoning_effort": "none"}


if __name__ == "__main__":
    test_stream()
    test_effort()
