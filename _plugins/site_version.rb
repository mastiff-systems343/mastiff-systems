# _plugins/site_version.rb  (Mastiff Systems)
#
# On every build:
#   site.version   -> v<version_base>.<commit count>   e.g. v1.0.338
#                     (ends in -dev when there are uncommitted changes)
#   site.data.commits -> commit history for commit-history.html
#
# Watch the terminal running Jekyll for the "Site version:" and
# "Commits loaded:" lines; any git error is printed there too.

require "open3"

module MastiffSystems
  class SiteVersion < Jekyll::Generator
    safe true
    priority :highest

    def generate(site)
      Dir.chdir(site.source) do
        count = git("rev-list", "--count", "HEAD")

        if count.empty?
          site.config["version"] = "v" + Time.now.strftime("%Y.%m.%d")
          site.data["commits"] = []
        else
          dirty = git("status", "--porcelain").empty? ? "" : "-dev"
          base  = site.config.fetch("version_base", "1.0")
          site.config["version"]     = "v#{base}.#{count}#{dirty}"
          site.config["version_sha"] = git("rev-parse", "--short", "HEAD")
          site.data["commits"]       = commit_history
        end
      end

      Jekyll.logger.info "Site version:", site.config["version"]
      Jekyll.logger.info "Commits loaded:", site.data["commits"].size.to_s
    end

    private

    # Newest first. Each entry: { "sha", "date" (YYYY-MM-DD), "author", "message" }
    def commit_history
      log = git("log", "--date=short", "--pretty=format:%h|%ad|%an|%s")
      log.lines.map(&:strip).reject(&:empty?).map do |line|
        sha, date, author, message = line.split("|", 4)
        { "sha" => sha, "date" => date, "author" => author, "message" => message }
      end
    end

    # Runs git, returns stdout as clean UTF-8 ("" on failure, error logged).
    def git(*args)
      out, err, status = Open3.capture3("git", "-c", "core.quotepath=off",
                                        "-c", "i18n.logOutputEncoding=UTF-8", *args)
      unless status.success?
        Jekyll.logger.warn "Site version:", "git #{args.first} failed: #{err.strip}"
        return ""
      end
      out.force_encoding("UTF-8").scrub("?").strip
    rescue Errno::ENOENT
      Jekyll.logger.warn "Site version:", "git not found on PATH"
      ""
    end
  end
end