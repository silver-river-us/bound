require "json"
require "uri"
require "../bound"
require "./parser"

module Bound
  module Editor
    module LSP
      extend self

      KEYWORDS = %w[architecture implementation context interface entity value behavior state module implements uses exposes relationship entrypoint import quality rules end]

      def run(input : IO = STDIN, output : IO = STDOUT)
        server = Server.new
        loop do
          body = read_message(input)
          break if body.nil?
          request = JSON.parse(body.not_nil!)
          response, notification = server.handle(request)
          if notification
            if uri = diagnostic_uri(request)
              write_message(output, {"jsonrpc" => "2.0", "method" => "textDocument/publishDiagnostics", "params" => {"uri" => uri, "diagnostics" => server.diagnostics(uri)}})
            end
            break if request["method"]?.try(&.as_s) == "exit"
          elsif response
            write_message(output, response)
          end
        end
      rescue ex
        STDERR.puts "bound-lsp: #{ex.message}"
        exit 1
      end

      def analyze(text : String) : Array(Hash(String, JSON::Any))
        begin
          architecture = Parser.parse(text)
          # Imported fragments depend on the workspace, so defer those checks to
          # the CLI while the editor buffer is still in memory.
          return [] of Hash(String, JSON::Any) unless architecture.contexts.values.all? { |context| context.imports.empty? }
          architecture.validate!
          [] of Hash(String, JSON::Any)
        rescue ex : Error
          position = {"line" => JSON::Any.new([ex.line - 1, 0].max), "character" => JSON::Any.new([ex.column - 1, 0].max)}
          diagnostic = {"range" => JSON::Any.new({"start" => JSON::Any.new(position), "end" => JSON::Any.new({"line" => position["line"], "character" => JSON::Any.new(position["character"].as_i + 1)})}), "severity" => JSON::Any.new(1), "source" => JSON::Any.new("bound"), "message" => JSON::Any.new(ex.message || "invalid architecture")}
          [diagnostic]
        end
      end

      private class Server
        @documents = {} of String => String

        def handle(request : JSON::Any) : {Hash(String, JSON::Any)?, Bool}
          method = request["method"]?.try(&.as_s) || ""
          id = request["id"]?
          if id.nil? || id.not_nil!.raw.nil?
            handle_notification(method, request["params"]?)
            return {nil.as(Hash(String, JSON::Any)?), true}
          end
          result = case method
                   when "initialize"
                     {"capabilities" => {"textDocumentSync" => 1, "completionProvider" => {"triggerCharacters" => [":", " "]}}, "serverInfo" => {"name" => "bound-lsp", "version" => VERSION}}
                   when "textDocument/completion"
                     KEYWORDS.map { |keyword| {"label" => keyword, "kind" => 14} }
                   else
                     nil
                   end
          response = {"jsonrpc" => JSON::Any.new("2.0"), "id" => id.not_nil!, "result" => JSON.parse(result.to_json)}
          {response, false}
        end

        def diagnostics(uri : String)
          LSP.analyze(@documents[uri]? || "")
        end

        private def handle_notification(method : String, params : JSON::Any?)
          return unless params
          case method
          when "textDocument/didOpen"
            document = params["textDocument"]
            @documents[document["uri"].as_s] = document["text"].as_s
          when "textDocument/didChange"
            uri = params["textDocument"]["uri"].as_s
            changes = params["contentChanges"].as_a
            @documents[uri] = changes.last["text"].as_s unless changes.empty?
          when "textDocument/didClose"
            @documents.delete(params["textDocument"]["uri"].as_s)
          end
        end
      end

      private def diagnostic_uri(request : JSON::Any) : String?
        method = request["method"]?.try(&.as_s)
        return nil unless method == "textDocument/didOpen" || method == "textDocument/didChange"
        params = request["params"]?
        return nil unless params
        document = params.not_nil!["textDocument"]?
        return nil unless document
        document.not_nil!["uri"]?.try(&.as_s)
      end

      private def read_message(input : IO) : String?
        length = 0
        loop do
          line = input.gets
          return nil unless line
          line = line.rstrip("\r\n")
          break if line.empty?
          parts = line.split(":", 2)
          length = parts[1].strip.to_i if parts.size == 2 && parts[0].downcase == "content-length"
        end
        return nil if length <= 0
        buffer = Bytes.new(length)
        input.read_fully(buffer)
        String.new(buffer)
      end

      private def write_message(output : IO, value)
        body = value.to_json
        output << "Content-Length: #{body.bytesize}\r\n\r\n" << body
        output.flush
      end
    end
  end

  alias LSP = Editor::LSP
end
