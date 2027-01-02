#!/bin/sh
# Checks that a logbook and a backup from version 1.0 (the first on the App Store)
# still open in the current version, and that new backups restore. Needs a Mac with
# Xcode and the full git history:  sh Tests/UpgradeCheck/run.sh
set -eu
cd "$(dirname "$0")/../.."
released=c8ae26b
work=$(mktemp -d)
mkdir "$work/old"
for file in Models/Stay Models/VanEntry Services/LogbookExport; do
  git show "$released:VanLogbook/$file.swift" > "$work/old/$(basename $file).swift"
done
# The same module name as the app, as both versions of it have.
xcrun swiftc -parse-as-library -module-name VanLogbook "$work"/old/*.swift Tests/UpgradeCheck/old.swift -o "$work/old-app"
xcrun swiftc -parse-as-library -module-name VanLogbook VanLogbook/Models/Stay.swift VanLogbook/Models/VanEntry.swift \
  VanLogbook/Models/Expense.swift VanLogbook/Services/KmAlert.swift VanLogbook/Services/LogbookExport.swift \
  VanLogbook/Services/CostsTable.swift \
  Tests/UpgradeCheck/new.swift -o "$work/new-app"
"$work/old-app" "$work"
"$work/new-app" "$work"
