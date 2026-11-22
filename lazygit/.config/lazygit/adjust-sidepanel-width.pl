use strict;
use warnings;

if (/^(  sidePanelWidth:[ \t]*)([0-9.]+)/) {
    my ($setting, $width) = ($1, $2);
    my $new_width = $width + $ENV{STEP};
    $new_width = 0.10 if $new_width < 0.10;
    $new_width = 0.80 if $new_width > 0.80;

    substr($_, length($setting), length($width)) = sprintf("%.2f", $new_width);
}
