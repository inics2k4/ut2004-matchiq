//=============================================================================
// MatchIQLogger v4.0 - Open log ONLY when match starts, close when it ends.
//
// Log lifecycle:
//   PreBeginPlay   - detect map/date, set up rotation bookkeeping only
//   Warmup ends    - OpenLog() called HERE for the first time
//   Match ends     - CloseLog() via FinalizeLog()
//   Map vote/change- CloseLog() via Level.NextURL check in Tick
//
// This guarantees the file is only open during an actual live match,
// preventing any data from a previous map leaking into the next log.
//=============================================================================
class MatchIQLogger extends Mutator
    config(MatchIQLogger);

var config float  LogInterval;
var config bool   bLogDamage;
var config bool   bLogPositions;
var config bool   bLogFlagEvents;
var config bool   bLogKills;
var config int    MaxLogAgeSecs;
var config int    MaxLogs;

// Accessible from MatchIQLoggerRules
var FileLog       DataLog;       // None until warmup ends
var bool          bLogClosed;    // true after FinalizeLog() or if never opened
var bool          bInWarmup;     // true until first real match start

var string        LogFileName;
var float         LastLogTime;
var float         MatchStartTime;
var int           FrameCount;
var MatchIQLoggerRules MyRules;

// TAM round score tracking - poll Teams[].Score each tick to detect round wins
var int           LastRedScore;
var int           LastBlueScore;

var Actor         UTCompWarmup;
var bool          bWarmupSearchDone;

var string        IndexFileName;
var array<string> LogIndex;

// -----------------------------------------------------------------------
// PreBeginPlay - build filename and cache metadata. Do NOT open log yet.
// -----------------------------------------------------------------------
event PreBeginPlay()
{
    local string DateStr;
    local int    Limit;
    local FileLog Eraser;

    // Skip the entry/transition level immediately
    if (Level.IsEntry())
    {
        bLogClosed = true;
        Log("MatchIQLogger: Skipping entry/transition level");
        return;
    }

    // Build date string from system clock - reliable in PreBeginPlay.
    // Map name is NOT read here because GetURLMap() can return the previous
    // map name during level transition. It is read in OpenMatchLog() instead,
    // after the level is fully initialized.
    DateStr = Level.Year  $ "-"
            $ ZeroPad(Level.Month,  2) $ "-"
            $ ZeroPad(Level.Day,    2) $ "_"
            $ ZeroPad(Level.Hour,   2) $ "-"
            $ ZeroPad(Level.Minute, 2);

    LogFileName   = "MatchIQLogger_PENDING_" $ DateStr;
    IndexFileName = "MatchIQLogger_index";

    // Rotation bookkeeping (no file I/O yet for current log)
    Limit = MaxLogs;
    if (Limit <= 0) Limit = 100;
    while (LogIndex.Length >= Limit)
    {
        Eraser = Spawn(class'FileLog');
        if (Eraser != None)
        {
            Eraser.OpenLog(LogIndex[0]);
            Eraser.CloseLog();
            Eraser.Destroy();
        }
        LogIndex.Remove(0, 1);
    }

    // Header fields are built in OpenMatchLog() when warmup ends,
    // at which point GetURLMap() is guaranteed to return the correct map name.

    DataLog        = None;
    bLogClosed     = false;
    bInWarmup      = true;
    bWarmupSearchDone = false;
    MatchStartTime = Level.TimeSeconds;
    LastLogTime    = Level.TimeSeconds;

    Log("MatchIQLogger: Initialized - log opens when warmup ends (" $ DateStr $ ")");
}

// -----------------------------------------------------------------------
// PostBeginPlay - register GameRules
// -----------------------------------------------------------------------
function PostBeginPlay()
{
    Super.PostBeginPlay();

    if (bLogClosed) return; // entry level

    MyRules = Spawn(class'MatchIQLoggerRules');
    if (MyRules != None)
    {
        MyRules.Logger = Self;
        if (Level.Game.GameRulesModifiers == None)
            Level.Game.GameRulesModifiers = MyRules;
        else
            Level.Game.GameRulesModifiers.AddGameRules(MyRules);
    }
}

// -----------------------------------------------------------------------
// OpenMatchLog - called exactly once when warmup ends
// -----------------------------------------------------------------------
function OpenMatchLog()
{
    local string MapName;

    if (DataLog != None) return; // already open

    // Read map name HERE - guaranteed correct after level fully initializes.
    // GetURLMap() in PreBeginPlay can return the previous map name during transition.
    MapName = Left(Level.GetURLMap(), 40);
    if (MapName == "")
        MapName = "UnknownMap";

    // Build the real filename now that we have the correct map name
    LogFileName = "MatchIQLogger_" $ MapName $ "_" $ Mid(LogFileName, Len("MatchIQLogger_PENDING_"));

    DataLog = Spawn(class'FileLog');
    if (DataLog == None)
    {
        Log("MatchIQLogger: ERROR - FileLog spawn failed");
        bLogClosed = true;
        return;
    }

    DataLog.OpenLog(LogFileName);

    // Reset score tracking for TAM round detection
    LastRedScore  = 0;
    LastBlueScore = 0;

    // Write header with fresh values - all correct at match-start time
    DataLog.Logf("##UT2KLOGGER_V2");
    DataLog.Logf("##MAP|"        $ Level.GetURLMap());
    DataLog.Logf("##GAMETYPE|"   $ string(Level.GetGameClass()));
    DataLog.Logf("##DATE|"       $ Level.Year $"-"$ Level.Month $"-"$ Level.Day);
    DataLog.Logf("##TIME|"       $ Level.Hour $":"$ Level.Minute $":"$ Level.Second);
    DataLog.Logf("##INTERVAL|"   $ LogInterval);
    DataLog.Logf("##RADARRANGE|" $ Level.CustomRadarRange);
    DataLog.Logf("##RADARTEX|"   $ string(Level.RadarMapImage));
    DataLog.Logf("#TYPE|TIME|DATA...");
    DataLog.Logf("MATCH|0.00|START");

    // Register in rotation index now that the file actually exists
    LogIndex[LogIndex.Length] = LogFileName;
    SaveConfig();

    Log("MatchIQLogger: Log opened - " $ LogFileName);
}

// -----------------------------------------------------------------------
// FinalizeLog - write closing line and close file
// -----------------------------------------------------------------------
function FinalizeLog(string Reason)
{
    if (bLogClosed) return;
    bLogClosed = true;

    if (DataLog == None)
    {
        // Log was never opened (match never started / still in warmup)
        Log("MatchIQLogger: Discarded (warmup only) - " $ Reason);
        return;
    }

    DataLog.Logf("MATCH|" $ GameTime() $ "|" $ Reason);
    DataLog.CloseLog();
    DataLog = None;
    Log("MatchIQLogger: Log closed - " $ Reason);
}

// -----------------------------------------------------------------------
// Warmup detection
// Checks multiple signals to determine when the real match has started.
// Signal priority:
//   1. UTComp_Warmup.bWarmupEnded == True  (most reliable for UTComp/WS3SPN/TAM)
//      Set ONLY on the real match start, never on soft restarts between rounds.
//   2. UTComp_Warmup.bInWarmup == False AND bWaitingToStartMatch == False
//      Secondary check in case bWarmupEnded is not set (older UTComp versions).
//   3. bWaitingToStartMatch == False (vanilla UT2004, no UTComp)
//      Fallback when no UTComp_Warmup actor exists.
// -----------------------------------------------------------------------
function SearchForWarmupActor()
{
    local Actor A;
    if (bWarmupSearchDone) return;
    if (Level.TimeSeconds - MatchStartTime < 2.0) return;

    foreach DynamicActors(class'Actor', A)
    {
        if (A.IsA('UTComp_Warmup'))
        {
            UTCompWarmup = A;
            Log("MatchIQLogger: Found UTComp_Warmup actor");
            break;
        }
    }
    bWarmupSearchDone = true;

    if (UTCompWarmup == None)
        Log("MatchIQLogger: No UTComp_Warmup found - using bWaitingToStartMatch fallback");
}

function bool WarmupOver()
{
    SearchForWarmupActor();
    if (!bWarmupSearchDone) return false;

    if (UTCompWarmup != None)
    {
        // Primary: bWarmupEnded is True only after the REAL warmup ends
        // (not on soft restarts between TAM rounds).
        if (UTCompWarmup.GetPropertyText("bWarmupEnded") ~= "True")
            return true;

        // Secondary: both flags agree match has started
        if (!(UTCompWarmup.GetPropertyText("bInWarmup") ~= "True")
            && !Level.Game.bWaitingToStartMatch)
            return true;

        return false;
    }

    // Vanilla fallback: match started when no longer waiting
    return !Level.Game.bWaitingToStartMatch;
}

// -----------------------------------------------------------------------
// Tick
// -----------------------------------------------------------------------
function Tick(float DeltaTime)
{
    local Pawn    P;
    local float   Now;
    local string  Team;
    local vector  Loc;
    local rotator Rot;
    local int     RedNow, BlueNow;

    if (bLogClosed) return;

    Now = Level.TimeSeconds;

    // Map change detected: Level.NextURL is set by Level.ServerTravel()
    // immediately, before any actor teardown. 5s grace period avoids
    // false triggers if NextURL is briefly set at level startup.
    if (Level.NextURL != "" && (Now - MatchStartTime) > 5.0)
    {
        FinalizeLog("MAPCHANGE");
        return;
    }

    // Still in warmup
    if (bInWarmup)
    {
        if (Level.Game != None && WarmupOver())
        {
            bInWarmup      = false;
            MatchStartTime = Level.TimeSeconds;
            OpenMatchLog();
        }
        return;
    }

    // Log not open yet (shouldn't happen, but guard)
    if (DataLog == None) return;

    // Poll team scores each tick to detect TAM round wins.
    // Teams[0].Score and Teams[1].Score are incremented by EndRound() in ClanArena
    // when a round ends. We log a SCORE line whenever either value changes.
    // Cast to TeamGame to access Teams[] - if not a team game this is None (safe).
    if (TeamGame(Level.Game) != None)
    {
        RedNow  = int(TeamGame(Level.Game).Teams[0].Score);
        BlueNow = int(TeamGame(Level.Game).Teams[1].Score);
        if (RedNow != LastRedScore || BlueNow != LastBlueScore)
        {
            LastRedScore  = RedNow;
            LastBlueScore = BlueNow;
            DataLog.Logf("SCORE|" $ GameTime() $ "|" $ RedNow $ "|" $ BlueNow);
        }
    }

    // Match ended normally
    if (Level.Game != None && Level.Game.bGameEnded)
    {
        FinalizeLog("END");
        return;
    }

    // Optional hard timeout
    if (MaxLogAgeSecs > 0 && (Now - MatchStartTime) > float(MaxLogAgeSecs))
    {
        FinalizeLog("TIMEOUT");
        return;
    }

    // Position snapshots
    if (!bLogPositions) return;
    if ((Now - LastLogTime) < LogInterval) return;

    LastLogTime = Now;
    FrameCount++;

    foreach DynamicActors(class'Pawn', P)
    {
        if (P == None || P.PlayerReplicationInfo == None || P.Health <= 0)
            continue;

        Loc = P.Location;
        Rot = P.Rotation;

        if (P.PlayerReplicationInfo.Team != None)
            Team = string(P.PlayerReplicationInfo.Team.TeamIndex);
        else
            Team = "-1";

        DataLog.Logf(
            "POS"
            $ "|" $ GameTime()
            $ "|" $ P.PlayerReplicationInfo.PlayerName
            $ "|" $ Team
            $ "|" $ int(Loc.X)
            $ "|" $ int(Loc.Y)
            $ "|" $ int(Loc.Z)
            $ "|" $ (Rot.Yaw & 65535)
            $ "|" $ P.Health
        );
    }
}

// -----------------------------------------------------------------------
// ServerTraveling - safety net
// -----------------------------------------------------------------------
function ServerTraveling(string URL, bool bItems)
{
    FinalizeLog("MAPCHANGE");
    if (NextMutator != None)
        NextMutator.ServerTraveling(URL, bItems);
}

// -----------------------------------------------------------------------
// Destroyed - safety net
// -----------------------------------------------------------------------
function Destroyed()
{
    FinalizeLog("SHUTDOWN");
    Super.Destroyed();
}

// -----------------------------------------------------------------------
// CTF Flags
// -----------------------------------------------------------------------
function bool CheckReplacement(Actor Other, out byte bSuperRelevant)
{
    local MatchIQFlagWatcher Watcher;
    if (bLogFlagEvents && Other.IsA('CTFFlag'))
    {
        Watcher = Spawn(class'MatchIQFlagWatcher');
        if (Watcher != None)
            Watcher.SetupWatch(Self, CTFFlag(Other));
    }
    return Super.CheckReplacement(Other, bSuperRelevant);
}

function NotifyFlagEvent(string EventType, string PlayerName, string Team, vector FlagLoc)
{
    if (bLogClosed || bInWarmup || DataLog == None) return;
    DataLog.Logf("FLAG|" $ GameTime() $ "|" $ EventType $ "|" $ PlayerName
        $ "|" $ Team $ "|" $ int(FlagLoc.X) $ "|" $ int(FlagLoc.Y) $ "|" $ int(FlagLoc.Z));
}

// -----------------------------------------------------------------------
// Login / Logout
// -----------------------------------------------------------------------
function ModifyLogin(out string Portal, out string Options)
{
    local string PlayerName;
    if (!bLogClosed && DataLog != None && !bInWarmup)
    {
        PlayerName = Level.Game.ParseOption(Options, "Name");
        if (PlayerName == "") PlayerName = "Unknown";
        DataLog.Logf("JOIN|" $ GameTime() $ "|" $ PlayerName);
    }
    if (NextMutator != None)
        NextMutator.ModifyLogin(Portal, Options);
}

function NotifyLogout(Controller Exiting)
{
    if (!bLogClosed && DataLog != None && !bInWarmup
        && Exiting != None && Exiting.PlayerReplicationInfo != None)
        DataLog.Logf("LEAVE|" $ GameTime() $ "|" $ Exiting.PlayerReplicationInfo.PlayerName);
    if (NextMutator != None)
        NextMutator.NotifyLogout(Exiting);
}

// -----------------------------------------------------------------------
// Kill logging (called by MatchIQLoggerRules)
// -----------------------------------------------------------------------
function LogKill(Controller Killer, Controller Killed)
{
    local string KillerName, KilledName, KillerTeam, KilledTeam, Weapon;
    local vector KilledLoc;

    if (bLogClosed || bInWarmup || DataLog == None) return;

    if (Killer != None && Killer.PlayerReplicationInfo != None)
        KillerName = Killer.PlayerReplicationInfo.PlayerName;
    else KillerName = "World";

    if (Killed != None && Killed.PlayerReplicationInfo != None)
        KilledName = Killed.PlayerReplicationInfo.PlayerName;
    else KilledName = "Unknown";

    if (Killer != None && Killer.PlayerReplicationInfo != None
        && Killer.PlayerReplicationInfo.Team != None)
        KillerTeam = string(Killer.PlayerReplicationInfo.Team.TeamIndex);
    else KillerTeam = "-1";

    if (Killed != None && Killed.PlayerReplicationInfo != None
        && Killed.PlayerReplicationInfo.Team != None)
        KilledTeam = string(Killed.PlayerReplicationInfo.Team.TeamIndex);
    else KilledTeam = "-1";

    if (Killer != None && Killer.Pawn != None && Killer.Pawn.Weapon != None)
        Weapon = string(Killer.Pawn.Weapon.Class);
    else Weapon = "Unknown";

    if (Killed != None && Killed.Pawn != None)
        KilledLoc = Killed.Pawn.Location;

    DataLog.Logf("KILL|" $ GameTime()
        $ "|" $ KillerName $ "|" $ KillerTeam
        $ "|" $ KilledName $ "|" $ KilledTeam
        $ "|" $ Weapon
        $ "|" $ int(KilledLoc.X) $ "|" $ int(KilledLoc.Y) $ "|" $ int(KilledLoc.Z));
}

// -----------------------------------------------------------------------
// Helpers
// -----------------------------------------------------------------------
function string GameTime()
{
    local float t;
    t = Level.TimeSeconds - MatchStartTime;
    return Left(string(t), 8);
}

function string ZeroPad(int Value, int Digits)
{
    local string S;
    S = string(Value);
    while (Len(S) < Digits) S = "0" $ S;
    return S;
}

defaultproperties
{
    LogInterval       = 0.250000
    bLogDamage        = True
    bLogPositions     = True
    bLogFlagEvents    = True
    bLogKills         = True
    MaxLogAgeSecs     = 0
    MaxLogs           = 100
    bInWarmup         = True
    bWarmupSearchDone = False
    GroupName         = "MatchIQLogger"
    FriendlyName      = "UT2004 MatchIQ Logger"
    Description       = "Logs match data for UT2004 MatchIQ tactical analysis."
}
