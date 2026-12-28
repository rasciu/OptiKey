# Generates the "four corners" dynamic keyboard XML files from layout.json.
# Do not edit the generated XML files by hand: change layout.json (or this script) and run it again.
$ErrorActionPreference = 'Stop'

$layout = Get-Content -Raw -Encoding UTF8 (Join-Path $PSScriptRoot 'layout.json') | ConvertFrom-Json

# Grid is 16 x 10. Corner keys are squares of "cornerKeySize" cells (layout.json), the scratchpad sits
# at the top and the central column of every page holds space, back (or speak on the home page) and
# delete. Every other cell is left empty (a place to rest the eyes)
$rows = 10
$cols = 16
$size = $layout.cornerKeySize
# Above 4 the corner keys would overlap the central column
if ($size -lt 1 -or $size -gt 4) { throw "cornerKeySize must be between 1 and 4" }

# "Space" is centred, so its width must be even; the central column is 4 cells wide
$spaceWidth = $layout.spaceKeyWidth
if ($spaceWidth -notin 2, 4) { throw "spaceKeyWidth must be 2 or 4" }
$spaceCol = ($cols - $spaceWidth) / 2
# It starts below the scratchpad and must leave the central key free
$spaceHeight = $layout.spaceKeyHeight
if ($spaceHeight -notin 1, 2) { throw "spaceKeyHeight must be 1 or 2" }

$corners = @(
    @{ Row = 0; Col = 0 }, @{ Row = 0; Col = $cols - $size },
    @{ Row = $rows - $size; Col = 0 }, @{ Row = $rows - $size; Col = $cols - $size }
)

# Keys which are not a plain character
$specialKeys = @{
    space  = @{ Label = 'Spazio';   Command = '<Text>&#32;</Text>' }
    enter  = @{ Label = 'Invio';    Command = '<Text>&#10;</Text>' }
    delete = @{ Label = 'Cancella'; Command = '<Action>BackOne</Action>' }
}

function ConvertTo-XmlValue([string]$value) {
    # Newlines in labels are written as the two characters \n, which OptiKey understands
    [System.Security.SecurityElement]::Escape($value).Replace("`n", '\n')
}

function Get-FileName([string]$id) { "QA-$id.xml" }

function New-CornerKey($corner, [string]$label, [string]$commands) {
    "    <DynamicKey Row=`"$($corner.Row)`" Col=`"$($corner.Col)`" Width=`"$size`" Height=`"$size`">" +
    "<Label>$(ConvertTo-XmlValue $label)</Label>$commands</DynamicKey>"
}

# Writes one keyboard page and, recursively, all the pages it links to.
# Depth is the number of pages between this one and the home page.
function Write-Keyboard([string]$id, $entries, [int]$depth) {
    if ($entries.Count -gt $corners.Count) { throw "Keyboard '$id' has more than $($corners.Count) keys" }

    # A page with only two keys uses opposite (diagonal) corners, so they are as far apart as possible
    $positions = if ($entries.Count -eq 2) { @($corners[0], $corners[3]) } else { $corners }

    $keys = for ($i = 0; $i -lt $entries.Count; $i++) {
        $entry = $entries[$i]

        if ($entry -isnot [string]) {
            # A group: open its page, keeping this one in the back stack
            Write-Keyboard $entry.id $entry.keys ($depth + 1)
            New-CornerKey $positions[$i] $entry.label "<ChangeKeyboard BackReturnsHere=`"true`">$(Get-FileName $entry.id)</ChangeKeyboard>"
        }
        else {
            if ($specialKeys.ContainsKey($entry)) {
                $label = $specialKeys[$entry].Label
                $command = $specialKeys[$entry].Command
            }
            else {
                $label = $entry.ToUpper()
                $command = "<Text>$(ConvertTo-XmlValue $entry)</Text>"
            }
            # After typing, go back one page per level so we land on the home page again
            $back = '<Action>BackFromKeyboard</Action>' * $depth
            New-CornerKey $positions[$i] $label "$command$back"
        }
    }

    # The home page starts with a clean scratchpad when opened; inner pages keep the text
    $persist = if ($depth -gt 0) { "`n  <PersistScratchpad>True</PersistScratchpad>" } else { '' }

    # Central key: "back" on inner pages, "speak" on the home page (a back key there would
    # leave this keyboard, too easy to hit by mistake). Both get the longer lock-on time.
    $centre = if ($depth -gt 0) { @{ Label = 'Indietro'; Action = 'BackFromKeyboard' } }
              else { @{ Label = 'Parla'; Action = 'Speak' } }
    $keys = @($keys) + "    <DynamicKey Row=`"4`" Col=`"6`" Width=`"4`" Height=`"2`" LockOnTime=`"$($layout.centreLockOnTimeMs)`"><Label>$($centre.Label)</Label><Action>$($centre.Action)</Action></DynamicKey>"

    # "Space" is in the same place on every page, above the central key. It goes back to the home page,
    # ready for the next word. It is kept apart from "delete" to avoid confusing the two
    $space = $specialKeys.space
    $keys += "    <DynamicKey Row=`"2`" Col=`"$spaceCol`" Width=`"$spaceWidth`" Height=`"$spaceHeight`" LockOnTime=`"$($layout.centreLockOnTimeMs)`"><Label>$($space.Label)</Label>$($space.Command)$('<Action>BackFromKeyboard</Action>' * $depth)</DynamicKey>"

    # "Delete" is in the same place on every page, between the bottom corners, and stays on the page.
    # Same longer lock-on time as the central key, to avoid deleting by mistake
    $delete = $specialKeys.delete
    $keys += "    <DynamicKey Row=`"7`" Col=`"6`" Width=`"4`" Height=`"2`" LockOnTime=`"$($layout.centreLockOnTimeMs)`"><Label>$($delete.Label)</Label>$($delete.Command)</DynamicKey>"

    $xml = @"
<?xml version="1.0" encoding="utf-8"?>
<!-- Generated by Generate.ps1: do not edit by hand -->
<Keyboard>
  <Name>QA-$id</Name>
  <WindowState>Maximised</WindowState>
  <HideFromKeyboardMenu>$(if ($depth -gt 0) { 'True' } else { 'False' })</HideFromKeyboardMenu>$persist
  <Grid>
    <Rows>$rows</Rows>
    <Cols>$cols</Cols>
  </Grid>
  <Content>
    <Scratchpad Row="0" Col="4" Width="8" Height="2" />
$($keys -join "`n")
  </Content>
</Keyboard>
"@

    [System.IO.File]::WriteAllText((Join-Path $PSScriptRoot (Get-FileName $id)), $xml, [System.Text.UTF8Encoding]::new($false))
}

# Remove previously generated pages so that renamed groups don't leave orphan files
Get-ChildItem $PSScriptRoot -Filter 'QA-*.xml' | Remove-Item

Write-Keyboard 'Home' $layout.home 0
