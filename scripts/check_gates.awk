# Check every routed ICG output in the steady-state activity window.
$1 == "$var" && $5 == "GCLK" { gates[$4]=1 }
$1 ~ /^1/ && (substr($1,2) in gates) { pulses[substr($1,2)]++ }
END {
    if (length(gates)!=17) { print "Unexpected gate count",length(gates); exit 1 }
    for (g in gates) if (pulses[g]+0 != expected) {
        print "Unexpected pulse count", g, pulses[g]+0, expected
        exit 1
    }
    print "All 17 gates passed with",expected,"pulses each"
}
