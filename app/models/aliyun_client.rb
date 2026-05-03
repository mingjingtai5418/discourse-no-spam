# frozen_string_literal: true

require "net/http"
require "uri"
require "json"
require "openssl"

module DiscourseAliyunModeration
  class AliyunClient
    PRODUCT = "green"
    REGION = "cn-shanghai"
    VERSION = "2018-05-09"

    def initialize
      @access_key_id = SiteSetting.aliyun_access_key_id
      @access_key_secret = SiteSetting.aliyun_access_key_secret
      @endpoint = SiteSetting.aliyun_endpoint
    end

    def moderate_text(content, options = {})
      service_type = options[:service_type] || SiteSetting.aliyun_service_type

      task = {
        dataId: SecureRandom.uuid,
        content: content
      }

      request_body = {
        scenes: [service_type],
        tasks: [task]
      }.to_json

      response = make_request("/green/text/scan", request_body)
      parse_response(response)
    end

    def moderate_image(image_url, options = {})
      service_type = options[:service_type] || "image"

      task = {
        dataId: SecureRandom.uuid,
        imageUrl: image_url
      }

      request_body = {
        scenes: [service_type],
        tasks: [task]
      }.to_json

      response = make_request("/green/image/scan", request_body)
      parse_response(response)
    end

    def moderate_images(image_urls, options = {})
      return { success: false, error: "No image URLs provided" } if image_urls.blank?

      service_type = options[:service_type] || "image"

      tasks = image_urls.map do |url|
        {
          dataId: SecureRandom.uuid,
          imageUrl: url
        }
      end

      request_body = {
        scenes: [service_type],
        tasks: tasks
      }.to_json

      response = make_request("/green/image/scan", request_body)
      parse_response(response)
    end

    private

    def make_request(path, request_body)
      uri = URI("https://#{@endpoint}#{path}")

      request = Net::HTTP::POST.new(uri)
      request.body = request_body
      request["Content-Type"] = "application/json"
      request["Accept"] = "application/json"
      request["x-acs-version"] = VERSION
      request["x-acs-signature-version"] = "1.0"

      signature = compute_signature(uri, request)
      request["Authorization"] = "ACS #{@access_key_id}:#{signature}"

      log_request(uri.path, request_body) if SiteSetting.aliyun_log_api_calls

      http = Net::HTTP.new(uri.hostname, uri.port)
      http.use_ssl = true
      http.open_timeout = 30
      http.read_timeout = 60

      response = http.request(request)

      log_response(response.body) if SiteSetting.aliyun_log_api_calls

      JSON.parse(response.body)
    rescue JSON::ParserError => e
      Rails.logger.error("[DiscourseAliyunModeration] Failed to parse response: #{e.message}")
      { "code" => "ParseError", "message" => e.message }
    rescue => e
      Rails.logger.error("[DiscourseAliyunModeration] API request failed: #{e.message}")
      { "code" => "RequestError", "message" => e.message }
    end

    def compute_signature(uri, request)
      string_to_sign = build_string_to_sign(uri, request)
      digest = OpenSSL::HMAC.digest(OpenSSL::Digest.new("sha1"), @access_key_secret, string_to_sign)
      Base64.strict_encode64(digest)
    end

    def build_string_to_sign(uri, request)
      method = "POST"
      accept = "application/json"
      content_type = "application/json"
      date = Time.now.utc.strftime("%a, %d %b %Y %H:%M:%S GMT")

      canonicalized_headers = "Accept:#{accept}\nContent-Type:#{content_type}\nDate:#{date}\n"

      canonicalized_resource = uri.path

      string_to_sign = "#{method}\n#{accept}\n#{content_type}\n#{date}\n#{canonicalized_headers}#{canonicalized_resource}"
      string_to_sign
    end

    def parse_response(response)
      return response unless response.is_a?(Hash)

      if response["code"] == "200" || response["success"] == true
        { success: true, data: response["data"] || response }
      else
        { success: false, error: response["message"] || response["code"], data: response }
      end
    rescue => e
      { success: false, error: e.message }
    end

    def log_request(path, body)
      Rails.logger.info("[DiscourseAliyunModeration] API Request: #{path}")
      Rails.logger.debug("[DiscourseAliyunModeration] Request Body: #{body}")
    end

    def log_response(body)
      Rails.logger.debug("[DiscourseAliyunModeration] Response: #{body}")
    end
  end
end