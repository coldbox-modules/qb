/**
 * A PostgreSQL grammar that lowercases every identifier before it is quoted.
 *
 * qb quotes every table, column and alias it generates. PostgreSQL stores a quoted identifier exactly as written
 * and folds an unquoted one to lowercase, so a migration that creates "FK_siteID" makes a column that plain SQL,
 * HQL or an ORM mapping can only reach by quoting it again. Lowercasing the names qb generates makes quoted and
 * unquoted names agree.
 *
 * Use it instead of the auto discovered grammar, only when the database is PostgreSQL:
 *
 * ```
 * moduleSettings.qb.defaultGrammar = "PostgresLowercaseGrammar@qb";
 * ```
 *
 * Things to know:
 * - Aliases are lowercased too, so `select( "firstName" )` returns a column named `firstname`.
 * - Tables and columns that already exist with mixed case, created with the regular PostgresGrammar, are no
 *   longer found. Rename them to lowercase first.
 */
component extends="qb.models.Grammars.PostgresGrammar" singleton {

    // Keep this grammar's unconditional folding, even for explicitly quoted identifiers.
    variables.legacyIdentifiersOnly = true;

    /**
     * Lowercases the identifier, then quotes it like the PostgresGrammar.
     *
     * @value The identifier to wrap.
     *
     * @return string
     */
    function wrapValue( required any value ) {
        if ( isSimpleValue( arguments.value ) && len( arguments.value ) && arguments.value != "*" ) {
            arguments.value = lCase( toString( arguments.value ) );
        }
        return super.wrapValue( arguments.value );
    }

    /**
     * Lowercases the table, column and schema names bound to the catalog queries behind hasTable and hasColumn,
     * so they match the lowercase names this grammar creates.
     *
     * @identifier The table, column, or schema identifier to prepare.
     *
     * @return The lowercase identifier.
     */
    public string function prepareSchemaIdentifierForLookup( required string identifier ) {
        return lCase( arguments.identifier );
    }

}
