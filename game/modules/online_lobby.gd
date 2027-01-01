@abstract
class_name OnlineLobby
extends Control
## The full-window screen that brings two players into one MatchSession.

@warning_ignore("unused_signal")
signal match_started()
@warning_ignore("unused_signal")
signal closed()


## Shows the lobby. Start the match with session.start_host() or session.start_client().
@abstract func setup(provider: MultiplayerProvider, session: MatchSession, library: DeckStore, config: MatchConfig) -> void


## Hides the lobby and closes the provider, unless a live session took it over.
@abstract func close() -> void
