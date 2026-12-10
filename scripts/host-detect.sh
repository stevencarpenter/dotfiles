#!/usr/bin/env bash
detect_host() {
  case "$(scutil --get LocalHostName 2>/dev/null || true)" in
    personal-mac | Stevens-MacBook-Pro) echo personal-mac ;;
    *) return 1 ;;
  esac
}
