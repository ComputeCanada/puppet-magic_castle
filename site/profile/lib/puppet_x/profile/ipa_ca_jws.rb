# frozen_string_literal: true

require 'base64'
require 'openssl'

# RFC 7515 compact serialization. Accept exactly one protected header so the
# download can never select the algorithm, the key or a different purpose.
module PuppetX
  module Profile
    module IpaCaJws
      HEADER = Base64.urlsafe_encode64('{"alg":"RS256","typ":"mc-ipa-ca+jws"}', padding: false).freeze

      def sign(data, pem)
        key = rsa_key(pem)
        input = "#{HEADER}.#{Base64.urlsafe_encode64(data, padding: false)}"
        "#{input}.#{Base64.urlsafe_encode64(key.sign('SHA256', input), padding: false)}"
      end

      def verify_jws(encoded, pem)
        header, payload, signature, extra = encoded.split('.', 4)
        unless header == HEADER && !payload.to_s.empty? && !signature.to_s.empty? && !extra
          raise Puppet::Error, 'Invalid IPA CA JWS envelope'
        end

        key = rsa_key(pem)
        unless key.verify('SHA256', decode(signature), "#{header}.#{payload}")
          raise Puppet::Error, 'Invalid IPA CA JWS signature'
        end

        decode(payload)
      end

      private

      def rsa_key(pem)
        key = OpenSSL::PKey.read(pem, '')
        raise Puppet::Error, 'RS256 requires an RSA key of at least 2048 bits' unless key.is_a?(OpenSSL::PKey::RSA) && key.n.num_bits >= 2048

        key
      end

      def decode(value)
        bytes = Base64.urlsafe_decode64(value)
        return bytes if Base64.urlsafe_encode64(bytes, padding: false) == value

        raise Puppet::Error, 'Non-canonical JWS encoding'
      rescue ArgumentError
        raise Puppet::Error, 'Invalid JWS encoding'
      end
    end
  end
end
