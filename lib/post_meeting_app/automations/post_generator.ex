defmodule PostMeetingApp.Automations.PostGenerator do
  @moduledoc """
  Generates social media posts and follow-up emails using OpenAI
  """

  defp api_key, do: Application.get_env(:post_meeting_app, :openai)[:api_key]
  defp api_url, do: Application.get_env(:post_meeting_app, :openai)[:api_url]

  def generate_post(transcript, instructions, meeting) do
    prompt = build_post_prompt(transcript, instructions, meeting)

    case call_openai(prompt) do
      {:ok, content} -> content
      {:error, _} -> "Error generating post. Please try again."
    end
  end

  def generate_follow_up_email(transcript, meeting) do
    prompt = build_email_prompt(transcript, meeting)

    case call_openai(prompt) do
      {:ok, content} -> content
      {:error, _} -> "Error generating email. Please try again."
    end
  end

  defp build_post_prompt(transcript, instructions, meeting) do
    """
    You are a social media content generator. Based on the following meeting transcript and instructions, generate a professional social media post.

    Meeting Title: #{meeting.title}
    Attendees: #{Enum.join(meeting.attendees || [], ", ")}
    Date: #{format_datetime(meeting.start_time)}

    Instructions for this automation:
    #{instructions}

    Meeting Transcript:
    #{transcript}

    Generate a social media post that:
    1. Is engaging and professional
    2. Highlights key takeaways from the meeting
    3. Follows the provided instructions
    4. Is appropriate for the target social network

    Return only the post content, no additional formatting or explanations.
    """
  end

  defp build_email_prompt(transcript, meeting) do
    """
    You are an email assistant. Based on the following meeting transcript, generate a professional follow-up email.

    Meeting Title: #{meeting.title}
    Attendees: #{Enum.join(meeting.attendees || [], ", ")}
    Date: #{format_datetime(meeting.start_time)}

    Meeting Transcript:
    #{transcript}

    Generate a follow-up email that:
    1. Thanks attendees for their time
    2. Summarizes key discussion points
    3. Outlines next steps or action items
    4. Is professional and concise

    Return only the email body content, no subject line or additional formatting.
    """
  end

  defp call_openai(prompt) do
    url = "#{api_url()}/chat/completions"
    headers = [
      {"Authorization", "Bearer #{api_key()}"},
      {"Content-Type", "application/json"}
    ]

    body =
      Jason.encode!(%{
        model: "gpt-4",
        messages: [
          %{
            role: "system",
            content: "You are a professional content writer specializing in business communications and social media."
          },
          %{role: "user", content: prompt}
        ],
        temperature: 0.7,
        max_tokens: 1000
      })

    case Finch.build(:post, url, headers, body) |> Finch.request(PostMeetingApp.Finch) do
      {:ok, %{status: 200, body: body}} ->
        data = Jason.decode!(body)
        content = get_in(data, ["choices", Access.at(0), "message", "content"])
        {:ok, content || "Error: No content generated"}

      {:ok, %{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      error ->
        error
    end
  end

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%B %d, %Y at %I:%M %p")
  end

  defp format_datetime(_), do: "Unknown date"
end

