require "application_system_test_case"
require "warden/test/helpers"

class SessionsTest < ApplicationSystemTestCase
  include Warden::Test::Helpers

  setup do
    @client = clients(:oneC)
    @session = sessions(:oneS)
    login_as users(:oneU), scope: :user
  end

  teardown { Warden.test_reset! }

  test "the client page lists sessions for that client" do
    visit client_url(@client)
    assert_selector "h2", text: "Sessions"
    assert_link href: client_session_path(@client, @session)
    assert_no_link href: client_session_path(clients(:twoC), sessions(:twoS))
  end

  test "create a session for a client" do
    visit clients_url
    click_link "Add session", href: new_client_session_path(@client, source: "index")
    fill_in "Date", with: Date.current
    fill_in "Duration", with: "1.5"
    select @session.service.name, from: "session_service_id"
    fill_in "Notes", with: "New appointment"
    click_on "Save"

    assert_current_path client_path(@client)
    session = @client.sessions.find_by!(notes: "New appointment")
    assert_equal 1.5, session.duration
    assert_link href: client_session_path(@client, session)
  end

  test "update a session" do
    visit client_session_url(@client, @session)
    find("details.dropdown summary").click
    click_link "Edit", href: edit_client_session_path(@client, @session)
    check "Paid"
    fill_in "Notes", with: "Updated appointment"
    click_on "Save"

    assert_current_path client_path(@client)
    assert_predicate @session.reload, :paid?
    assert_equal "Updated appointment", @session.notes
  end

  test "delete a session without deleting its client" do
    visit client_session_url(@client, @session)
    find("details.dropdown summary").click
    accept_confirm { click_button "Delete" }

    assert_current_path client_path(@client)
    assert_not Session.exists?(@session.id)
    assert Client.exists?(@client.id)
  end
end
