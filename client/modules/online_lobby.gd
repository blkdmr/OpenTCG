@abstract
class_name OnlineLobby
extends Control
## The full-window screen that brings two players into one MatchSession.

@warning_ignore("unused_signal")
signal match_started()
@warning_ignore("unused_signal")
signal closed()


## Shows the lobby. Start the match with session.start_client(). `accounts` is null when
## no accounts module is installed.
@abstract func setup(provider: MultiplayerProvider, session: MatchSession, library: DeckStore, config: MatchConfig, accounts: AccountsModule) -> void


## Hides the lobby and closes the provider, unless a live session took it over.
@abstract func close() -> void
