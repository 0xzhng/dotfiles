export default function (pi) {
  pi.on('context_with_system', ({ messages }) => ({
    // Tool declarations live on Pi's system messages; keep them, not the prompt text.
    messages: messages.map((message) => message.role === 'system'
      ? { ...message, content: '', sections: undefined }
      : message),
  }));
}
