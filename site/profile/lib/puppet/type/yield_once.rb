# frozen_string_literal: true

Puppet::Type.newtype(:yield_once) do
  @doc = 'Let other ready resources run before unblocking dependent resources.'

  newparam(:name, namevar: true)

  # The transaction graph retries unsuitable resources after draining the
  # ready queue. Yield only once so a lack of progress cannot exhaust retries.
  def suitable?
    return super if @yielded

    @yielded = true
    false
  end
end
