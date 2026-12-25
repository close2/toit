// A machine with everything.
statemachine   Connection   implements Closable:
    address/string  // The other side.
    constructor .address:
    abstract is-online -> bool
    open --retries/int=3 -> none: throw "ALREADY_OPEN"
    close -> none:
    // Comes before the members that follow.
    initial   state   offline:
        is-online: return false
        open --retries: become connecting   retries
    state failed: // Verbatim.
        is-online:   return false
    /** Tries to connect. */
    state connecting   retries / int   --organization-identifier/string="default-organization" --application-identifier/string="default":
        started ::= Time.now
        deadline := null
        is-online: return false
        close: become offline
        after   --s=30   --ms=( retries*100 ):   become failed
        run:
            link := connect address
            // Only if nobody else was faster.
            become online link --organization-identifier=organization-identifier --application-identifier=application-identifier
    state online
        link/Link // Verbatim.
        --organization-identifier/string:
      is-online: return true
    state active link/Link:
        enter: log "active"
        leave: link.close
        initial state idle:
            work:
                link.get: become busy (it + 1)
                if link.done: become idle
                else: become busy 0
        state busy count/int:
            is-online: return true
            // Gives up.
            after --m=5:
                log "too slow"
                become done
        state done:
    wait-online -> none: await: is-online

statemachine Small:
  initial state only:

become x/int: return x
state := become 3
