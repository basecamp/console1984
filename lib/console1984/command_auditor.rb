class Console1984::CommandAuditor
  REASON_ENV_KEY = "CONSOLE_REASON"
  REASON_LENGTH_LIMIT = 255

  mattr_accessor :known_agents, default: {
    "CLAUDECODE"      => "Claude Code",
    "CODEX_THREAD_ID" => "Codex"
  }

  private
    def record(command, statements)
      Console1984.session_logger.start_session(resolved_username, session_reason(command))
      Console1984.session_logger.before_executing([ statements ])
    end

    def resolved_username
      Console1984.username_resolver.current.presence || "unknown"
    end

    def session_reason(command)
      if agent = detected_agent
        command = "#{command} (via #{agent})"
      end

      [ command, given_reason ].compact.join(": ")
    end

    def detected_agent
      known_agents.find { |var, _| ENV[var].present? }&.last
    end

    # The authorization link (card, issue, support conversation) for this command, from CONSOLE_REASON.
    # It is shown in the audit UI, so keep it to one line of plain text: no control or format
    # characters (newlines, bidi overrides), no markup brackets, and a bounded length.
    def given_reason
      ENV.fetch(REASON_ENV_KEY, "").dup.force_encoding(Encoding::UTF_8).scrub("")
        .gsub(/[\p{Cc}\p{Cf}<>]/, " ").squish
        .truncate(REASON_LENGTH_LIMIT, omission: "…")
        .presence
    end
end
