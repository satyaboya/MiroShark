"""
LLM client wrapper
Unified API calls using OpenAI format.
Supports OpenAI-compatible APIs and Claude Code CLI.
"""

import json
import os
import re
from typing import Optional, Dict, Any, List
from openai import OpenAI

from ..config import Config


def create_llm_client(
    api_key: Optional[str] = None,
    base_url: Optional[str] = None,
    model: Optional[str] = None,
    timeout: float = 300.0
):
    if Config.LLM_PROVIDER == 'claude-code':
        from .claude_code_client import ClaudeCodeClient
        return ClaudeCodeClient(model=model, timeout=timeout)
    return LLMClient(api_key=api_key, base_url=base_url, model=model, timeout=timeout)


def create_smart_llm_client(timeout: float = 300.0):
    if not Config.SMART_MODEL_NAME:
        return create_llm_client(timeout=timeout)

    provider = Config.SMART_PROVIDER or Config.LLM_PROVIDER

    if provider == 'claude-code':
        from .claude_code_client import ClaudeCodeClient
        return ClaudeCodeClient(model=Config.SMART_MODEL_NAME, timeout=timeout)

    return LLMClient(
        api_key=Config.SMART_API_KEY or Config.LLM_API_KEY,
        base_url=Config.SMART_BASE_URL or Config.LLM_BASE_URL,
        model=Config.SMART_MODEL_NAME,
        timeout=timeout,
    )


class LLMClient:
    """LLM client using OpenAI-compatible APIs"""

    def __init__(
        self,
        api_key: Optional[str] = None,
        base_url: Optional[str] = None,
        model: Optional[str] = None,
        timeout: float = 300.0
    ):
        self.api_key = api_key or Config.LLM_API_KEY
        self.base_url = base_url or Config.LLM_BASE_URL
        self.model = model or Config.LLM_MODEL_NAME

        if not self.api_key:
            raise ValueError("LLM_API_KEY is not configured")

        self.client = OpenAI(
            api_key=self.api_key,
            base_url=self.base_url,
            timeout=timeout,
        )

        # Ollama context window size — prevents prompt truncation
        self._num_ctx = int(os.environ.get('OLLAMA_NUM_CTX', '8192'))

        # Thinking mode disable flag — required for Qwen3.5 and similar
        # reasoning models when used via oMLX or any OpenAI-compatible server
        self._disable_thinking = Config.LLM_DISABLE_THINKING

    def _is_ollama(self) -> bool:
        """Check if we're talking to an Ollama server."""
        return '11434' in (self.base_url or '')

    def _build_extra_body(self) -> Optional[Dict]:
        """
        Build provider-specific extra_body:
        - Ollama: passes num_ctx to prevent prompt truncation
        - oMLX / any server with thinking models: disables chain-of-thought
          so structured JSON outputs are clean and parseable
        """
        if self._is_ollama() and self._num_ctx:
            return {"options": {"num_ctx": self._num_ctx}}
        if self._disable_thinking:
            return {"chat_template_kwargs": {"enable_thinking": False}}
        return None

    @staticmethod
    def _strip_thinking(content: str) -> str:
        """
        Strip thinking/reasoning preamble from model output.
        Handles multiple formats:
          - <think>...</think> tags (DeepSeek, MiniMax)
          - Thinking Process:\\n... (Qwen3.5 in thinking mode)
          -  tags (some Anthropic-style models)
        """
        # Strip <think> / ', '', content)

        # Strip "Thinking Process:\n..." preamble (Qwen3.5 without enable_thinking=false)
        # Matches everything up to the first blank line after the thinking block
        content = re.sub(
            r'^(?:Thinking Process|思考过程|思维过程)[\s\S]*?\n\n',
            '',
            content,
            flags=re.IGNORECASE
        )

        return content.strip()

    def chat(
        self,
        messages: List[Dict[str, str]],
        temperature: float = 0.7,
        max_tokens: int = 4096,
        response_format: Optional[Dict] = None
    ) -> str:
        kwargs = {
            "model": self.model,
            "messages": messages,
            "temperature": temperature,
            "max_tokens": max_tokens,
        }

        if response_format:
            kwargs["response_format"] = response_format

        extra_body = self._build_extra_body()
        if extra_body:
            kwargs["extra_body"] = extra_body

        response = self.client.chat.completions.create(**kwargs)
        content = response.choices[0].message.content
        return self._strip_thinking(content)

    def chat_json(
        self,
        messages: List[Dict[str, str]],
        temperature: float = 0.3,
        max_tokens: int = 4096
    ) -> Dict[str, Any]:
        response = self.chat(
            messages=messages,
            temperature=temperature,
            max_tokens=max_tokens,
            response_format={"type": "json_object"}
        )

        # Clean up markdown code block markers
        cleaned = response.strip()
        cleaned = re.sub(r'^```(?:json)?\s*\n?', '', cleaned, flags=re.IGNORECASE)
        cleaned = re.sub(r'\n?```\s*$', '', cleaned)
        cleaned = cleaned.strip()

        try:
            return json.loads(cleaned)
        except json.JSONDecodeError:
            raise ValueError(f"Invalid JSON format returned by LLM: {cleaned}")
