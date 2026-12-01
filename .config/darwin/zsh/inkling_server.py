"""Run the pinned MLX-LM server with Inkling's response markers and effort setting."""

import json

from mlx_lm import server, utils

MODEL_START = "<|message_model|>"
THINK_START = "<|content_thinking|>"
TEXT_START = "<|content_text|>"
TOOL_START = "<|content_invoke_tool_json|>"
MESSAGE_END = "<|end_message|>"
EFFORTS = {"none", "minimal", "low", "medium", "high", "xhigh", "max"}

load_tokenizer = utils._load_tokenizer
handle_chat = server.APIHandler.handle_chat_completions


def parse_tool_call(text, tools):
    payload = json.loads(text)
    if not isinstance(payload, dict) or not isinstance(payload.get("args"), dict):
        raise ValueError("Expected an Inkling tool call with an args object")
    name = payload.get("name")
    if not isinstance(name, str) or not any(
        tool.get("function", {}).get("name") == name for tool in (tools or [])
    ):
        raise ValueError("Inkling called a tool that was not offered")
    return {"name": name, "arguments": payload["args"]}


def configure_tokenizer(tokenizer):
    vocab = tokenizer.get_vocab()
    if all(marker in vocab for marker in (MODEL_START, THINK_START, TEXT_START, TOOL_START, MESSAGE_END)):
        # The model writes a recipient name before a tool frame; it is not answer text.
        tokenizer._response_format = {"transitions": {
            "normal": [(MODEL_START, "header"), (TEXT_START, "normal"), (MESSAGE_END, "normal")],
            "header": [(THINK_START, "reasoning"), (TEXT_START, "normal"), (TOOL_START, "tool")],
            "reasoning": [(MESSAGE_END, "normal")],
            "tool": [(MESSAGE_END, "normal")],
        }}
        tokenizer._tool_call_start = TOOL_START
        tokenizer._tool_parser = parse_tool_call
    return tokenizer


def inkling_load_tokenizer(*args, **kwargs):
    return configure_tokenizer(load_tokenizer(*args, **kwargs))


def inkling_chat(handler):
    # Pi sends nested template kwargs; OpenAI-compatible clients can send top-level effort.
    effort = handler.body.get("reasoning_effort")
    if isinstance(effort, str) and effort in EFFORTS:
        handler.chat_template_kwargs = {
            "reasoning_effort": effort,
            **(handler.chat_template_kwargs or {}),
        }
    return handle_chat(handler)


if __name__ == "__main__":
    utils._load_tokenizer = inkling_load_tokenizer
    server.APIHandler.handle_chat_completions = inkling_chat
    server.main()
