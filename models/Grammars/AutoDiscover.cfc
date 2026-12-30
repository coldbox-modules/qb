component singleton {

    property name="wirebox" inject="wirebox";
    property name="grammar";
    property name="shouldWrapValues";
    variables.identifierMode = "legacy";

    function autoDiscoverGrammar() {
        cfdbinfo( type = "Version", name = "local.dbInfo" );

        var discoveredGrammar = "";
        switch ( dbInfo.DATABASE_PRODUCTNAME ) {
            case "MySQL":
            case "MariaDB":
                discoveredGrammar = wirebox.getInstance( "MySQLGrammar@qb" );
                break;
            case "Derby":
                discoveredGrammar = wirebox.getInstance( "DerbyGrammar@qb" );
                break;
            case "PostgreSQL":
                discoveredGrammar = wirebox.getInstance( "PostgresGrammar@qb" );
                break;
            case "Microsoft SQL Server":
                discoveredGrammar = wirebox.getInstance( "SQLServerGrammar@qb" );
                break;
            case "Oracle":
                discoveredGrammar = wirebox.getInstance( "OracleGrammar@qb" );
                break;
            case "SQLite":
                discoveredGrammar = wirebox.getInstance( "SQLiteGrammar@qb" );
                break;
            default:
                discoveredGrammar = wirebox.getInstance( "BaseGrammar@qb" );
        }

        return discoveredGrammar;
    }

    public AutoDiscover function setShouldWrapValues( required boolean shouldWrapValues ) {
        variables.shouldWrapValues = arguments.shouldWrapValues;
        if ( structKeyExists( variables, "grammar" ) && !isNull( variables.grammar ) ) {
            variables.grammar.setShouldWrapValues( arguments.shouldWrapValues );
        }
        return this;
    }

    public string function getIdentifierMode() {
        return variables.identifierMode;
    }

    public AutoDiscover function setIdentifierMode( required string identifierMode ) {
        if ( arguments.identifierMode != "native" && arguments.identifierMode != "legacy" ) {
            throw( type = "QBInvalidIdentifierMode", message = "identifierMode must be 'legacy' or 'native'." );
        }
        if ( structKeyExists( variables, "grammar" ) && !isNull( variables.grammar ) ) {
            applyIdentifierMode( variables.grammar, arguments.identifierMode );
        }
        variables.identifierMode = lCase( arguments.identifierMode );
        return this;
    }

    private void function applyIdentifierMode( required any grammar, required string identifierMode ) {
        if ( structKeyExists( arguments.grammar, "setIdentifierMode" ) ) {
            arguments.grammar.setIdentifierMode( arguments.identifierMode );
        } else if ( arguments.identifierMode != "legacy" ) {
            throw(
                type = "QBUnsupportedIdentifierMode",
                message = "The discovered grammar must implement setIdentifierMode to opt into native identifiers."
            );
        }
    }

    public any function getResolvedGrammar() {
        if ( !structKeyExists( variables, "grammar" ) || isNull( variables.grammar ) ) {
            var resolvedGrammar = autoDiscoverGrammar();
            if ( structKeyExists( variables, "shouldWrapValues" ) && !isNull( variables.shouldWrapValues ) ) {
                resolvedGrammar.setShouldWrapValues( variables.shouldWrapValues );
            }
            applyIdentifierMode( resolvedGrammar, variables.identifierMode );
            variables.grammar = resolvedGrammar;
        }
        return variables.grammar;
    }

    function onMissingMethod( missingMethodName, missingMethodArguments ) {
        return invoke( getResolvedGrammar(), missingMethodName, missingMethodArguments );
    }

}
