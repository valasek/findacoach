require "application_system_test_case"
require "warden/test/helpers"

class ClientsTest < ApplicationSystemTestCase
  include Warden::Test::Helpers

  setup do
    @client = clients(:oneC)
    login_as users(:oneU), scope: :user
  end

  teardown { Warden.test_reset! }

  test "the index lists only the signed-in coach's clients" do
    visit clients_url
    assert_selector "h1", text: "Clients"
    assert_link @client.name, href: client_path(@client)
    assert_no_link href: client_path(clients(:twoC))
  end

  test "create a client for the signed-in coach" do
    visit clients_url
    click_on "New client"
    fill_in "Name", with: "Example Client"
    fill_in "Email", with: "new-client@example.com"
    fill_in "Notes", with: "First appointment"
    click_on "Save"

    assert_selector "h1", text: "Example Client"
    client = users(:oneU).clients.find_by!(email: "new-client@example.com")
    assert_current_path client_path(client)
    assert_equal "First appointment", client.notes
  end

  test "update a client" do
    visit client_url(@client)
    find("details.dropdown summary").click
    click_link "Edit", href: edit_client_path(@client)
    fill_in "Name", with: "Updated Client"
    click_on "Save"

    assert_current_path clients_path
    assert_link "Updated Client", href: client_path(@client)
    assert_equal "Updated Client", @client.reload.name
  end

  test "delete a client and associated sessions" do
    visit client_url(@client)
    find("details.dropdown summary").click
    accept_confirm { click_button "Delete" }

    assert_current_path clients_path
    assert_not Client.exists?(@client.id)
    assert_not Session.exists?(client_id: @client.id)
  end
end
