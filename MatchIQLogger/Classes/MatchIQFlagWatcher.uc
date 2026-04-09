//=============================================================================
// MatchIQFlagWatcher - Polls CTFFlag actors to capture flag events.
// Spawned by MatchIQLogger.CheckReplacement() whenever a CTFFlag is created.
//=============================================================================
class MatchIQFlagWatcher extends Actor;

var MatchIQLogger  Logger;
var CTFFlag     WatchedFlag;
var bool        bWasTaken;
var bool        bWasHome;

function SetupWatch(MatchIQLogger L, CTFFlag F)
{
    Logger      = L;
    WatchedFlag = F;
    bWasHome    = F.bHome;
    bWasTaken   = false;
    SetTimer(0.1, true);
}

function Timer()
{
    local string PName, Team;
    local Pawn   Holder;

    if (WatchedFlag == None || Logger == None)
        return;

    // Resolve team string - no ternary operator in UnrealScript
    if (WatchedFlag.Team != None)
        Team = string(WatchedFlag.Team.TeamIndex);
    else
        Team = "?";

    // Flag just picked up
    if (!bWasTaken && WatchedFlag.Holder != None)
    {
        bWasTaken = true;
        Holder    = WatchedFlag.Holder;

        if (Holder.PlayerReplicationInfo != None)
            PName = Holder.PlayerReplicationInfo.PlayerName;
        else
            PName = "Unknown";

        Logger.NotifyFlagEvent("GRAB", PName, Team, WatchedFlag.Location);
    }

    // Flag dropped
    if (bWasTaken && WatchedFlag.Holder == None && !WatchedFlag.bHome)
    {
        bWasTaken = false;
        Logger.NotifyFlagEvent("DROP", "?", Team, WatchedFlag.Location);
    }

    // Flag returned home
    if (!bWasHome && WatchedFlag.bHome)
    {
        bWasTaken = false;
        bWasHome  = true;
        Logger.NotifyFlagEvent("RETURN", "?", Team, WatchedFlag.Location);
    }

    // Flag captured
    if (bWasTaken && WatchedFlag.bHome && WatchedFlag.Holder == None)
    {
        Logger.NotifyFlagEvent("CAPTURE", "?", Team, WatchedFlag.Location);
        bWasTaken = false;
        bWasHome  = true;
    }

    bWasHome = WatchedFlag.bHome;
}

defaultproperties
{
    bHidden    = True
    RemoteRole = ROLE_None
}
