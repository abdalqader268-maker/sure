# Answers a question about the Zakat page with one small, tool-free call to the
# configured LLM provider. Sure's full chat sends its tools and long system
# prompt, which small hosted models reject as too large.
class Zakat::Assistant
  Answer = Data.define(:question, :text, :error)

  def initialize(assessment, family:, hawl: nil)
    @assessment = assessment
    @hawl = hawl
    @family = family
  end

  def ask(question)
    provider = Provider::Registry.preferred_llm_provider
    return Answer.new(question:, text: nil, error: :unavailable) unless provider

    response = provider.chat_response(
      question,
      model: Chat.default_model,
      instructions: instructions,
      family: @family
    )
    text = response.success? ? clean(response.data.messages.map(&:output_text).join("\n")) : nil

    if text.present?
      Answer.new(question:, text:, error: nil)
    else
      Rails.logger.warn("Zakat assistant failed: #{response.error&.message}")
      Answer.new(question:, text: nil, error: :failed)
    end
  end

  private
    # The hawl decides whether the zakat figure is owed now, so it joins the
    # list of figures the model must not recompute, marked as deciding.
    def instructions
      text = @assessment.assistant_instructions
      return text unless @hawl

      hawl_line = "- Hawl (lunar year), which decides whether zakat is due now: #{@hawl.summary} " \
                  "Never compute hawl dates yourself; quote these exactly.\n"
      text.sub(/^Follow the /) { "#{hawl_line}Follow the " }
    end

    # Reasoning models may return their thinking inline.
    def clean(text)
      text.to_s.gsub(%r{<think>.*?</think>}m, "").strip
    end
end
