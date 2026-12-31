component accessors="true" {

    property name="schemaBuilder";
    property name="grammar";
    property name="table";
    property name="commands";

    property name="queryOptions";
    property name="defaultSchema";

    property name="columns";
    property name="dropColumns";
    property name="indexes";

    property name="creating" default="false";
    property name="ifExists" default="false";

    public Blueprint function init(
        required SchemaBuilder schemaBuilder,
        required any grammar,
        struct queryOptions = {},
        string defaultSchema = ""
    ) {
        setSchemaBuilder( arguments.schemaBuilder );
        setGrammar( arguments.grammar );
        setQueryOptions( arguments.queryOptions );
        setDefaultSchema( arguments.defaultSchema );

        setColumns( [] );
        setDropColumns( [] );
        setCommands( [] );
        setIndexes( [] );

        return this;
    }



    /*====================================
    =            Column Types            =
    ====================================*/

    public Column function bigIncrements( required string name, string indexName ) {
        arguments.autoIncrement = true;
        param arguments.indexName = generateIndexName( "pk", arguments.name );
        appendIndex( type = "primary", columns = arguments.name, name = arguments.indexName );
        return unsignedBigInteger( argumentCollection = arguments );
    }

    public Column function bigInteger( required string name, numeric precision ) {
        arguments.type = "bigInteger";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function binary( required string name ) {
        arguments.type = "binary";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function bit( required string name, numeric length = 1 ) {
        arguments.type = "bit";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function boolean( required string name ) {
        arguments.length = 1;
        arguments.type = "boolean";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function char( required string name, numeric length = 1 ) {
        arguments.length = clamp( 1, arguments.length, 255 );
        arguments.type = "char";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function date( required string name ) {
        arguments.type = "date";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function datetime( required string name ) {
        arguments.type = "datetime";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function datetimeTz( required string name ) {
        arguments.type = "datetimeTz";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function decimal( required string name, numeric length = 10, numeric precision = 0 ) {
        arguments.type = "decimal";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function enum( required string name, required array values ) {
        prependCommand( "addType", { name: arguments.name, values: arguments.values } );
        arguments.type = "enum";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function float( required string name, numeric length = 10, numeric precision = 0 ) {
        arguments.type = "float";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function guid( required string name ) {
        arguments.type = "GUID";
        arguments.length = 36;
        return appendColumn( argumentCollection = arguments );
    }

    public Column function increments( required string name, string indexName ) {
        arguments.autoIncrement = true;
        param arguments.indexName = generateIndexName( "pk", arguments.name );
        appendIndex( type = "primary", columns = arguments.name, name = arguments.indexName );
        return unsignedInteger( argumentCollection = arguments );
    }

    public Column function integer( required string name, numeric precision ) {
        arguments.type = "integer";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function json( required string name ) {
        arguments.type = "json";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function jsonb( required string name ) {
        arguments.type = "jsonb";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function longText( required string name ) {
        arguments.type = "longText";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function unicodeLongText( required string name ) {
        arguments.type = "unicodeLongText";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function mediumIncrements( required string name, string indexName ) {
        arguments.autoIncrement = true;
        param arguments.indexName = generateIndexName( "pk", arguments.name );
        appendIndex( type = "primary", columns = arguments.name, name = arguments.indexName );
        return unsignedMediumInteger( argumentCollection = arguments );
    }

    public Column function mediumInteger( required string name, numeric precision ) {
        arguments.type = "mediumInteger";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function mediumText( required string name ) {
        arguments.type = "mediumText";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function unicodeMediumText( required string name ) {
        arguments.type = "unicodeMediumText";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function lineString( required string name ) {
        arguments.type = "lineString";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function money( required string name ) {
        arguments.type = "money";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function smallMoney( required string name ) {
        arguments.type = "smallMoney";
        return appendColumn( argumentCollection = arguments );
    }

    public Blueprint function morphs( required string name ) {
        var morphIdColumnName = arguments.name & "_id";
        var morphTypeColumnName = arguments.name & "_type";
        var morphIdColumn = unsignedInteger( morphIdColumnName );
        var morphTypeColumn = string( morphTypeColumnName );
        var morphIndex = appendIndex(
            type = "basic",
            name = "#arguments.name#_index",
            columns = [ morphIdColumnName, morphTypeColumnName ]
        );
        if ( !getCreating() ) {
            addColumn( morphIdColumn );
            addColumn( morphTypeColumn );
            addIndex( morphIndex );
        }
        return this;
    }

    public Blueprint function nullableMorphs( required string name ) {
        var morphIdColumnName = arguments.name & "_id";
        var morphTypeColumnName = arguments.name & "_type";
        var morphIdColumn = unsignedInteger( morphIdColumnName ).nullable();
        var morphTypeColumn = string( morphTypeColumnName ).nullable();
        var morphIndex = appendIndex(
            type = "basic",
            name = "#arguments.name#_index",
            columns = [ morphIdColumnName, morphTypeColumnName ]
        );
        if ( !getCreating() ) {
            addColumn( morphIdColumn );
            addColumn( morphTypeColumn );
            addIndex( morphIndex );
        }
        return this;
    }

    public Blueprint function nullableTimestamps() {
        var createdDate = appendColumn( name = "createdDate", type = "timestamp", isNullable = true );
        var modifiedDate = appendColumn( name = "modifiedDate", type = "timestamp", isNullable = true );
        if ( !getCreating() ) {
            addColumn( createdDate );
            addColumn( modifiedDate );
        }
        return this;
    }

    public Column function point( required string name ) {
        arguments.type = "point";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function polygon( required string name ) {
        arguments.type = "polygon";
        return appendColumn( argumentCollection = arguments );
    }

    public Expression function raw( sql ) {
        var expression = new qb.models.Query.Expression( arguments.sql );
        variables.columns.append( expression );
        return expression;
    }

    public Column function smallIncrements( required string name, string indexName ) {
        arguments.autoIncrement = true;
        param arguments.indexName = generateIndexName( "pk", arguments.name );
        appendIndex( type = "primary", columns = arguments.name, name = arguments.indexName );
        return unsignedSmallInteger( argumentCollection = arguments );
    }

    public Column function smallInteger( required string name, numeric precision ) {
        arguments.type = "smallInteger";
        return appendColumn( argumentCollection = arguments );
    }

    public Blueprint function softDeletes() {
        var deletedDate = appendColumn( name = "deletedDate", type = "timestamp", isNullable = true );
        if ( !getCreating() ) {
            addColumn( deletedDate );
        }
        return this;
    }

    public Blueprint function softDeletesTz() {
        var deletedDate = appendColumn( name = "deletedDate", type = "timestampTz", isNullable = true );
        if ( !getCreating() ) {
            addColumn( deletedDate );
        }
        return this;
    }

    public Column function string( required string name, numeric length ) {
        arguments.type = "string";
        param arguments.length = getSchemaBuilder().getDefaultStringLength();
        return appendColumn( argumentCollection = arguments );
    }

    public Column function unicodeString( required string name, numeric length ) {
        arguments.type = "unicodeString";
        param arguments.length = getSchemaBuilder().getDefaultStringLength();
        return appendColumn( argumentCollection = arguments );
    }

    public Column function text( required string name ) {
        arguments.type = "text";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function unicodeText( required string name ) {
        arguments.type = "unicodeText";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function time( required string name ) {
        arguments.type = "time";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function timeTz( required string name ) {
        arguments.type = "timeTz";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function timestamp( required string name, numeric precision ) {
        arguments.type = "timestamp";
        return appendColumn( argumentCollection = arguments );
    }

    public Blueprint function timestamps() {
        var createdDate = appendColumn( name = "createdDate", type = "timestamp" ).withCurrent();
        var modifiedDate = appendColumn( name = "modifiedDate", type = "timestamp" ).withCurrent();

        if ( !getCreating() ) {
            addColumn( createdDate );
            addColumn( modifiedDate );
        }

        return this;
    }

    public Column function timestampTz( required string name ) {
        arguments.type = "timestampTz";
        return appendColumn( argumentCollection = arguments );
    }

    public Blueprint function timestampsTz() {
        var createdDate = appendColumn( name = "createdDate", type = "timestampTz" ).withCurrent();
        var modifiedDate = appendColumn( name = "modifiedDate", type = "timestampTz" ).withCurrent();
        if ( !getCreating() ) {
            addColumn( createdDate );
            addColumn( modifiedDate );
        }
        return this;
    }

    public Column function tinyIncrements( required string name, string indexName ) {
        arguments.autoIncrement = true;
        param arguments.indexName = generateIndexName( "pk", arguments.name );
        appendIndex( type = "primary", columns = arguments.name, name = arguments.indexName );
        return unsignedTinyInteger( argumentCollection = arguments );
    }

    public Column function tinyInteger( required string name, numeric precision ) {
        arguments.type = "tinyInteger";
        return appendColumn( argumentCollection = arguments );
    }

    public Column function unsignedBigInteger( required string name, numeric precision ) {
        arguments.isUnsigned = true;
        return bigInteger( argumentCollection = arguments );
    }

    public Column function unsignedInteger( required string name, numeric precision ) {
        arguments.isUnsigned = true;
        return integer( argumentCollection = arguments );
    }

    public Column function unsignedMediumInteger( required string name, numeric precision ) {
        arguments.isUnsigned = true;
        return mediumInteger( argumentCollection = arguments );
    }

    public Column function unsignedSmallInteger( required string name, numeric precision ) {
        arguments.isUnsigned = true;
        return smallInteger( argumentCollection = arguments );
    }

    public Column function unsignedTinyInteger( required string name, numeric precision ) {
        arguments.isUnsigned = true;
        return tinyInteger( argumentCollection = arguments );
    }

    public Column function uuid( required string name ) {
        arguments.type = "UUID";
        arguments.length = 35;
        return appendColumn( argumentCollection = arguments );
    }



    /*===================================
    =            Constraints            =
    ===================================*/

    /**
     * Create a foreign key constraint from one or more columns.
     * Follow up this call with calls to the `TableIndex` `references` and `onTable` methods.
     *
     * @columns The column or array of columns that references a key or keys on another table.
     * @name    The name of the foreign key constraint.
     *          Default: A generated name consisting of the table name and column name(s).
     *
     * @returns The created TableIndex instance.
     */
    public TableIndex function foreignKey( required any columns, string name ) {
        arguments.columns = arrayWrap( arguments.columns );
        param arguments.name = generateIndexName( "fk", arguments.columns );
        return appendIndex( type = "foreign", foreignKey = arguments.columns, name = arguments.name );
    }

    /**
     * Create a generic index from one or more columns.
     *
     * @columns The column or array of columns that make up the index.
     * @name    The name of the index constraint.
     *          Default: A generated name consisting of the table name and column name(s).
     *
     * @returns The created TableIndex instance.
     */
    public TableIndex function index( required any columns, string name ) {
        arguments.columns = arrayWrap( arguments.columns );
        param arguments.name = generateIndexName( "idx", arguments.columns );
        return appendIndex( type = "basic", columns = arguments.columns, name = arguments.name );
    }

    /**
     * Create a primary key constraint from one or more columns.
     *
     * @columns The column or array of columns that make up the primary key.
     * @name    The name of the primary key constraint.
     *          Default: A generated name consisting of the table name and column name(s).
     *
     * @returns The created TableIndex instance.
     */
    public TableIndex function primaryKey( required any columns, string name ) {
        arguments.columns = arrayWrap( arguments.columns );
        param arguments.name = generateIndexName( "pk", arguments.columns );
        return appendIndex( type = "primary", columns = arguments.columns, name = arguments.name );
    }

    /**
     * Create a unique constraint from one or more columns.
     *
     * @columns The column or array of columns that make up the unique constraint.
     * @name    The name of the unique constraint.
     *          Default: A generated name consisting of the table name and column name(s).
     *
     * @returns The created TableIndex instance.
     */
    public TableIndex function unique( required any columns, string name ) {
        arguments.columns = arrayWrap( arguments.columns );
        param arguments.name = generateIndexName( "unq", arguments.columns );
        return appendIndex( type = "unique", columns = arguments.columns, name = arguments.name );
    }

    /**
     * Create a default constraint from a column.
     *
     * @columns The column that makes up the default constraint.
     * @name    The name of the default constraint.
     *          Default: A generated name consisting of the table name and column name.
     *
     * @returns The created TableIndex instance.
     */
    public TableIndex function default( required string column, string name ) {
        throw(
            type = "UnsupportedOperation",
            message = "Named default constraints are not supported.",
            detail = "Set a column default by chaining `.default( value )` from the column definition."
        );
    }


    /*======================================
    =            Alter Commands            =
    ======================================*/

    public Blueprint function addColumn( required any column ) {
        addCommand( "addColumn", { column: arguments.column } );
        return this;
    }

    public Blueprint function dropColumn( required any name ) {
        addCommand( "dropColumn", { name: arguments.name } );
        return this;
    }

    public Blueprint function modifyColumn( required any name, required any column ) {
        addCommand( "modifyColumn", { from: arguments.name, to: arguments.column } );
        return this;
    }

    public Blueprint function renameColumn( required any name, required any column ) {
        addCommand( "renameColumn", { from: arguments.name, to: arguments.column } );
        return this;
    }

    public Blueprint function addConstraint( required TableIndex constraint ) {
        addCommand( "addConstraint", { index: arguments.constraint } );
        return this;
    }

    public Blueprint function dropConstraint( required any name ) {
        if ( !isSimpleValue( arguments.name ) ) {
            dropConstraint( arguments.name.getName() );
        } else {
            addCommand( "dropConstraint", { name: arguments.name } );
        }
        return this;
    }

    public Blueprint function addIndex( required any columns, string name ) {
        if ( !isSimpleValue( arguments.columns ) && !isArray( arguments.columns ) ) {
            return addIndex( arguments.columns.getColumns(), arguments.columns.getName() );
        }

        arguments.columns = arrayWrap( arguments.columns );
        param arguments.name = generateIndexName( "idx", arguments.columns );
        addCommand(
            "addIndex",
            {
                index: createIndex( type = "basic", columns = arguments.columns, name = arguments.name ),
                table: getTable()
            }
        );
        return this;
    }

    public Blueprint function dropIndex( required any name ) {
        if ( !isSimpleValue( arguments.name ) ) {
            dropIndex( arguments.name.getName() );
        } else {
            addCommand( "dropIndex", { name: arguments.name } );
        }
        return this;
    }

    public Blueprint function dropForeignKey( required any name ) {
        if ( !isSimpleValue( arguments.name ) ) {
            dropForeignKey( arguments.name.getName() );
        } else {
            addCommand( "dropForeignKey", { name: arguments.name } );
        }
        return this;
    }

    public Blueprint function renameConstraint( required any oldName, required any newName ) {
        if ( !isSimpleValue( arguments.oldName ) ) {
            arguments.oldName = arguments.oldName.getName();
        }
        if ( !isSimpleValue( arguments.newName ) ) {
            arguments.newName = arguments.newName.getName();
        }
        addCommand( "renameConstraint", { from: arguments.oldName, to: arguments.newName } );
        return this;
    }



    /*=======================================
    =            Command Helpers            =
    =======================================*/

    public Blueprint function addCommand( required string command, struct parameters = {} ) {
        variables.commands.append( new SchemaCommand( type = arguments.command, parameters = arguments.parameters ) );
        return this;
    }

    public Blueprint function prependCommand( required string command, struct parameters = {} ) {
        variables.commands.prepend( new SchemaCommand( type = arguments.command, parameters = arguments.parameters ) );
        return this;
    }

    public Column function appendColumn() {
        var newColumn = new Column( this );
        newColumn.populate( arguments );
        variables.columns.append( newColumn );
        return newColumn;
    }

    public TableIndex function appendIndex() {
        var newIndex = createIndex( argumentCollection = arguments );
        variables.indexes.append( newIndex );
        return newIndex;
    }

    public TableIndex function createIndex() {
        var newIndex = new TableIndex( this );
        newIndex.populate( arguments );
        return newIndex;
    }

    public array function toSql() {
        var originalCommands = [];
        for ( var command in variables.commands ) {
            originalCommands.append( command );
        }
        var originalIndexes = [];
        for ( var index in variables.indexes ) {
            originalIndexes.append( index );
        }
        var statements = [];
        try {
            // we use a for loop here because we can potentially modify this array while looping over it.
            for ( var i = 1; i <= variables.commands.len(); i++ ) {
                var command = variables.commands[ i ];
                var grammar = getGrammar();
                grammar.pushShouldWrapValuesContext( getSchemaBuilder().getShouldWrapValues() );
                try {
                    var result = invoke(
                        grammar,
                        "compile#command.getType()#",
                        { blueprint: this, commandParameters: command.getParameters() }
                    );
                } finally {
                    grammar.popShouldWrapValuesContext();
                }
                if ( isArray( result ) ) {
                    statements.append( result, true );
                } else if ( isSimpleValue( result ) && result != "" ) {
                    statements.append( result );
                }
            }
            return statements;
        } finally {
            setCommands( originalCommands );
            setIndexes( originalIndexes );
        }
    }

    private array function arrayWrap( required any value ) {
        return isArray( arguments.value ) ? arguments.value : [ arguments.value ];
    }

    /**
     * Compose a generated name from physical names. Delimiters in the original
     * table and column names are syntax and must not become part of the index.
     */
    public string function generateIndexName( required string prefix, required any columns ) {
        var columnList = isArray( arguments.columns ) ? arrayToList( arguments.columns, "_" ) : arguments.columns;
        var qualifiedTable = getTable();
        if (
            ( !findOneOf( """[`", qualifiedTable ) && !findOneOf( """[`", columnList ) ) ||
            !variables.schemaBuilder.usesNativeIdentifiers()
        ) {
            return arguments.prefix & "_" & listLast( qualifiedTable, "." ) & "_" & columnList;
        }

        var parser = variables.grammar.getIdentifierParser();
        var tableName = trim( parser.lastPart( qualifiedTable ) );
        var generatedName = variables.grammar.prepareSchemaIdentifierForLookup( arguments.prefix ) &
        "_" & variables.grammar.prepareSchemaIdentifierForLookup( tableName );
        var delimited = parser.isDelimited( tableName );
        for ( var columnName in arrayWrap( arguments.columns ) ) {
            generatedName &= "_" & variables.grammar.prepareSchemaIdentifierForLookup( columnName );
            delimited = delimited || parser.isDelimited( columnName );
        }
        return delimited ? variables.grammar.quoteCatalogIdentifier( generatedName ) : generatedName;
    }

    private numeric function clamp( required numeric lowerLimit, required numeric result, required numeric upperLimit ) {
        arguments.result = ceiling( arguments.result );
        arguments.result = min( arguments.result, arguments.upperLimit );
        return max( arguments.lowerLimit, arguments.result );
    }

}
