# frozen_string_literal: true

require 'test_helper'

# Chrome 158 rejects Capybara's wildcard origin during session reset.
# Remove this fallback when https://github.com/teamcapybara/capybara/issues/2865 is fixed.
module ChromeSessionReset
  private

  def execute_cdp(command, params = {})
    super
  rescue Selenium::WebDriver::Error::InvalidArgumentError => e
    raise unless command == 'Storage.clearDataForOrigin' && params[:origin] == '*' &&
                 e.message.include?('* is not a valid URL')

    super('Network.clearBrowserCookies')
    return unless params.fetch(:storageTypes).split(',').include?('local_storage')

    super(command, origin: Capybara.current_session.server.base_url, storageTypes: 'local_storage')
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeSessionReset)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [1400, 1400]
end
