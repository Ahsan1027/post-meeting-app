defmodule PostMeetingApp.Social do
  alias PostMeetingApp.Social.{LinkedInClient, FacebookClient}
  alias PostMeetingApp.Automations
  alias PostMeetingApp.Accounts

  def post_to_linkedin(user_id, post_id) do
    post = Automations.get_social_post!(post_id)
    token = Accounts.get_oauth_token(user_id, :linkedin)

    if token do
      case LinkedInClient.post_update(token.access_token, post.content) do
        {:ok, %{"id" => external_id}} ->
          Automations.mark_posted(post, external_id)
          {:ok, post}

        error ->
          error
      end
    else
      {:error, :no_token}
    end
  end

  def post_to_facebook(user_id, post_id) do
    post = Automations.get_social_post!(post_id)
    token = Accounts.get_oauth_token(user_id, :facebook)

    if token do
      case FacebookClient.post_to_feed(token.access_token, post.content) do
        {:ok, %{"id" => external_id}} ->
          Automations.mark_posted(post, external_id)
          {:ok, post}

        error ->
          error
      end
    else
      {:error, :no_token}
    end
  end
end

