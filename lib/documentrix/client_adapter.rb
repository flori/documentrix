# Wraps an embedding client and normalizes its response shape.
#
# Detects the client dialect once in +initialize+ via +respond_to?+:
# an Ollama client exposes +embed+ (legacy /api/embed) while a Camel
# client exposes +embeddings+ (OpenAI /v1/embeddings). +fetch_embeddings+
# always returns +Array<Array<Float>>+, collapsing the two wire shapes
# so callers never have to know which protocol they are speaking.
class Documentrix::ClientAdapter
  # @return [:ollama, :camel] the detected client dialect
  attr_reader :client_type

  # @param client [#embed, #embeddings] the embedding client to wrap
  # @raise [ArgumentError] if the client responds to neither +embed+
  #   nor +embeddings+
  def initialize(client)
    @client = client
    @client_type =
      if    client.respond_to?(:embed)      then :ollama
      elsif client.respond_to?(:embeddings) then :camel
      else
        raise ArgumentError,
          "client #{client.class} does not respond to #embeddings or #embed"
      end
  end

  # @param model [String] the embedding model name
  # @param input [String, Array<String>] the text(s) to embed
  # @param options [Hash] optional model parameters
  #
  # @return [Array<Array<Float>>] one vector per input
  def fetch_embeddings(model:, input:, options: {})
    case @client_type
    when :ollama
      Array(@client.embed(model:, input:, options:).embeddings)
    when :camel
      Array(@client.embeddings(model:, input:, options:).data).map(&:embedding)
    end
  end
end
