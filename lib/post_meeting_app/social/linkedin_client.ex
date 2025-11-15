defmodule PostMeetingApp.Social.LinkedInClient do
  @moduledoc """
  Client for LinkedIn API
  """

  @base_url "https://api.linkedin.com/v2"

  def post_update(access_token, text) do
    url = "#{@base_url}/ugcPosts"
    headers = [
      {"Authorization", "Bearer #{access_token}"},
      {"Content-Type", "application/json"},
      {"X-Restli-Protocol-Version", "2.0.0"}
    ]

    # Get user's URN
    case get_user_urn(access_token) do
      {:ok, author_urn} ->
        body =
          Jason.encode!(%{
            author: author_urn,
            lifecycleState: "PUBLISHED",
            specificContent: %{
              "com.linkedin.ugc.ShareContent" => %{
                shareCommentary: %{
                  text: text
                },
                shareMediaCategory: "NONE"
              }
            },
            visibility: %{
              "com.linkedin.ugc.MemberNetworkVisibility" => "PUBLIC"
            }
          })

        case Finch.build(:post, url, headers, body) |> Finch.request(PostMeetingApp.Finch) do
          {:ok, %{status: 201, body: body}} ->
            # LinkedIn returns the post ID in the Location header or body
            {:ok, Jason.decode!(body)}

          {:ok, %{status: status, body: body}} ->
            {:error, {:http_error, status, body}}

          error ->
            error
        end

      error ->
        error
    end
  end

  defp get_user_urn(access_token) do
    url = "#{@base_url}/me"
    headers = [{"Authorization", "Bearer #{access_token}"}]

    case Finch.build(:get, url, headers) |> Finch.request(PostMeetingApp.Finch) do
      {:ok, %{status: 200, body: body}} ->
        data = Jason.decode!(body)
        urn = "urn:li:person:#{data["id"]}"
        {:ok, urn}

      {:ok, %{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      error ->
        error
    end
  end
end

