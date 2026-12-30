/**
 * Query Builder for fluently creating SQL queries.
 */
component displayname="QueryBuilder" accessors="true" extends="qb.models.Query.JsonQueryBuilderSupport" {

    /**
     * The specific grammar that will compile the builder statements.
     * e.g. MySQLGrammar, OracleGrammar, etc.
     */
    property name="grammar";

    /**
     * Query utilities shared across multiple models.
     */
    property name="utils";

    /**
     * Resolved return formatter.
     * If provided as a callback, its result is returned as the result of the builder.
     * Named formatters are resolved through the return formatter registry.
     * @default "array"
     */
    property name="returnFormat";

    /**
     * Registry used to resolve named return formats.
     */
    property name="returnFormatterRegistry";

    /**
     * preventDuplicateJoins
     * If true, QB will introspect all existing JoinClauses for a match before creating a new join clause.
     * If a match is found, qb will otherwise disregard the new .join() instead of appending it to the query.
     * @default false
     */
    property name="preventDuplicateJoins";

    /**
     * validateOperatorsAndCombinators
     * If true, QB validates operators and combinators in where/having clauses.
     * @default true
     */
    property name="validateOperatorsAndCombinators";

    /**
     * If true, QB validates that selected columns have unique output names.
     * This validation is recommended in development and should be disabled in production.
     * @default false
     */
    property name="validateDuplicateSelectColumns";

    /**
     * If true, QB throws when queryExecute returntype options are passed.
     * If false, QB strips those options so return formatters always receive a query.
     * @default false
     */
    property name="validateQueryExecuteReturnType";

    /**
     * paginationCollector
     * A component or struct with a `generateWithResults` method.
     * The `generateWithResults` method will recieve the following arguments:
     * - `totalRecords`
     * - `results`
     * - `page`
     * - `maxRows`
     * and a `generateSimpleWithResults` method.
     * The `generateSimpleWithResults` method will recieve the following arguments:
     * - `results`
     * - `page`
     * - `maxRows`
     * @default cbpaginator.models.Pagination
     */
    property name="paginationCollector";

    /**
     * columnFormatter callback
     * If provided, each column is passed to it before being added to the query.
     * Provides a hook for libraries like Quick to influence columns names.
     * @default Identity
     */
    property name="columnFormatter";


    /**
     * If provided, the parent query will be called if no methods
     * match on this query builder. Default: null
     */
    property name="parentQuery";

    /**
     * A struct of default options for the query builder.
     * These options will be merged with any options passed.
     */
    property name="defaultOptions";

    /**
     * The defined SQLCommenter for this builder.
     * Defaults to a NullSQLCommenter that does nothing.
     */
    property name="sqlCommenter";

    /*
     * shouldMaxRowsOverrideToAll callback
     * A callback to determine if the maxRows value passed should be treated as if ALL (or no maxrows) was passed.
     * Useful for integration with libraries like DataTables that sends -1 to mean "all records".
     * @default Overrides to all on any value <= 0
     */
    property name="shouldMaxRowsOverrideToAll";

    /**
     * The query log for this builder.
     */
    property name="queryLog" type="array";

    /**
     * If true, executed queries are appended to the query log.
     * @default true
     */
    property name="collectQueryLog" type="boolean";

    /**
     * Tracks whether this builder contains SQL compiled by its current grammar.
     */
    property name="grammarCompiledFrom" type="boolean";
    property name="grammarCompiledJoin" type="boolean";

    /******************** Query Properties ********************/

    /**
     * Flag to bring back only distinct values.
     * @default false
     */
    property name="distinct" type="boolean";

    /**
     * The aggregate option and column to execute.
     * e.g. { type = "count", column = "*" }
     * @default {}
     */
    property name="aggregate" type="struct";

    /**
     * An array of columns to select.
     * Columns are an array of structs with `type` and `value` keys.
     * @default [ { "type": "raw", "value": "*" } ]
     */
    property name="columns" type="array";

    /**
     * The base table of the query. Default: null
     */
    property name="tableName" type="any";

    /**
     * A raw FOR clause. Only supported on SQL Server. Default: null
     */
    property name="forClause" type="any";

    /**
     * The alias name for the base table. Default: null
     */
    property name="alias" type="any";

    /**
     * The type of lock for the table. Default: `none`
     * Expected values are `none`, `nolock`, `shared`, `update`, and `custom`.
     */
    property name="lockType" type="string";

    /**
     * The value for a custom lock.
     */
    property name="lockValue" type="string";

    /**
     * An array of JOIN statements.
     * @default []
     */
    property name="joins" type="array";

    /**
     * An array of WHERE statements.
     * @default []
     */
    property name="wheres" type="array";

    /**
     * An array of GROUP BY statements.
     * @default []
     */
    property name="groups" type="array";

    /**
     * An array of HAVING statements.
     * @default []
     */
    property name="havings" type="array";

    /**
     * An array of UNION statements.
     * @default []
     */
    property name="unions" type="array";

    /**
     * An array of ORDER BY statements.
     * @default []
     */
    property name="orders" type="array";

    /**
     * An array of COMMON TABLE EXPRESSION (CTE) statements.
     * @default []
     */
    property name="commonTables" type="array";

    /**
     * The LIMIT value, if any.
     */
    property name="limitValue" type="numeric";

    /**
     * The OFFSET value, if any.
     */
    property name="offsetValue" type="numeric";

    /**
     * An array of columns to return from an insert statement.
     * @default []
     */
    property name="returning" type="array";

    /**
     * An array of columns to return from an insert statement.
     * @default []
     */
    property name="updates" type="struct";

    /**
     * Used to quickly identify QueryBuilder instances
     * instead of resorting to `isInstanceOf` which is slow.
     */
    this.isBuilder = true;

    /**
     * Object holding all of the different bindings.
     * Bindings are separated by the different clauses
     * so we can serialize them in the correct order.
     */
    variables.bindings = {
        "commonTables": [],
        "aggregate": [],
        "select": [],
        "from": [],
        "join": [],
        "where": [],
        "groupBy": [],
        "having": [],
        "orderBy": [],
        "union": [],
        "insert": [],
        "insertRaw": [],
        "update": []
    };

    /**
     * Array holding the valid directions that a column can be sorted by in an order by clause.
     */
    variables.directions = [ "asc", "desc" ];

    /**
     * Creates an empty query builder.
     *
     * @grammar                     The grammar to use when compiling queries.
     *                              Default: qb.models.Grammars.BaseGrammar
     * @utils                       A collection of query utilities.
     *                              Default: qb.models.Query.QueryUtils
     * @returnFormat                The closure (or string format shortcut) that modifies the query
     *                              and is eventually returned to the caller. Default: 'array'
     * @returnFormatterRegistry     Registry used to resolve named return formatters.
     * @preventDuplicateJoins       Whether QB should ignore a .join() statement that matches an existing join
     *                              Default: false
     * @validateOperatorsAndCombinators
     *                              Whether QB validates operators/combinators before storing clauses.
     *                              Default: true
     * @validateDuplicateSelectColumns
     *                              Whether QB validates selected columns have unique output names.
     *                              Recommended in development and disabled in production. Default: false
     * @validateQueryExecuteReturnType
     *                              Whether QB throws when queryExecute returntype options are passed.
     *                              Default: false
     * @paginationCollector         The closure that processes the pagination result.
     *                              Default: cbpaginator.models.Pagination
     * @columnFormatter             The closure that modifies each column before being
     *                              added to the query. Default: Identity
     * @parentQuery                 An optional parent query that will be called when
     *                              a method isn't found on this query builder.
     * @defaultOptions              The default queryExecute options to use for this
     *                              builder. This will be merged in each execution.
     * @sqlCommenter                A component to gather and apply SQL comments according
     *                              to the sqlcommenter specification.
     * @shouldMaxRowsOverrideToAll  Callback function to determine if a given maxrows value
     *                              should be treated as all records.
     * @collectQueryLog             Whether this builder should append execution data to queryLog.
     *                              Default: true
     *
     * @return                      qb.models.Query.QueryBuilder
     */
    public QueryBuilder function init(
        grammar = new qb.models.Grammars.BaseGrammar(),
        utils = new qb.models.Query.QueryUtils(),
        returnFormat = "array",
        returnFormatterRegistry,
        preventDuplicateJoins = false,
        validateOperatorsAndCombinators = true,
        validateQueryExecuteReturnType = false,
        paginationCollector = new cbpaginator.models.Pagination(),
        columnFormatter,
        parentQuery,
        defaultOptions = {},
        sqlCommenter = new qb.models.SQLCommenter.NullSQLCommenter(),
        shouldMaxRowsOverrideToAll,
        boolean collectQueryLog = true,
        boolean validateDuplicateSelectColumns = false
    ) {
        variables.collaborators = {};
        variables.grammar = arguments.grammar;
        variables.utils = arguments.utils;

        setPreventDuplicateJoins( arguments.preventDuplicateJoins );
        setValidateOperatorsAndCombinators( arguments.validateOperatorsAndCombinators );
        setValidateDuplicateSelectColumns( arguments.validateDuplicateSelectColumns );
        setValidateQueryExecuteReturnType( arguments.validateQueryExecuteReturnType );
        if ( isNull( arguments.returnFormatterRegistry ) ) {
            arguments.returnFormatterRegistry = new qb.models.Query.ReturnFormatterRegistry( arguments.utils );
        }
        setReturnFormatterRegistry( arguments.returnFormatterRegistry );
        if ( isNull( arguments.columnFormatter ) ) {
            arguments.columnFormatter = identityColumnFormatter;
        }
        setPaginationCollector( arguments.paginationCollector );
        setColumnFormatter( arguments.columnFormatter );
        if ( !isNull( arguments.parentQuery ) ) {
            setParentQuery( arguments.parentQuery );
        }
        param variables.defaultOptions = {};
        setReturnFormat( arguments.returnFormat );
        mergeDefaultOptions( arguments.defaultOptions );
        setSqlCommenter( arguments.sqlCommenter );
        setCollectQueryLog( arguments.collectQueryLog );

        if ( isNull( arguments.shouldMaxRowsOverrideToAll ) ) {
            arguments.shouldMaxRowsOverrideToAll = defaultShouldMaxRowsOverrideToAll;
        }
        setShouldMaxRowsOverrideToAll( arguments.shouldMaxRowsOverrideToAll );

        setDefaultValues();

        return this;
    }

    /**
     * Internal. Starts an empty builder with another builder's configuration.
     */
    public QueryBuilder function inheritConfiguration(
        required QueryBuilder source,
        paginationCollector = new cbpaginator.models.Pagination()
    ) {
        variables.collaborators = {};
        variables.grammar = arguments.source.getGrammar();
        variables.utils = arguments.source.getUtils();
        variables.preventDuplicateJoins = arguments.source.getPreventDuplicateJoins();
        variables.validateOperatorsAndCombinators = arguments.source.getValidateOperatorsAndCombinators();
        variables.validateDuplicateSelectColumns = arguments.source.getValidateDuplicateSelectColumns();
        variables.validateQueryExecuteReturnType = arguments.source.getValidateQueryExecuteReturnType();
        variables.returnFormatterRegistry = arguments.source.getReturnFormatterRegistry();
        setReturnFormat( arguments.source.getReturnFormat() );
        variables.sqlCommenter = arguments.source.getSqlCommenter();
        variables.collectQueryLog = arguments.source.getCollectQueryLog();
        variables.shouldMaxRowsOverrideToAll = arguments.source.getShouldMaxRowsOverrideToAll();
        variables.paginationCollector = arguments.paginationCollector;
        variables.columnFormatter = arguments.source.getColumnFormatter();
        if ( isNull( variables.columnFormatter ) ) {
            variables.columnFormatter = identityColumnFormatter;
        }
        variables.parentQuery = arguments.source.getParentQuery();
        variables.defaultOptions = {};
        mergeDefaultOptions( arguments.source.getDefaultOptions() );
        setDefaultValues();
        variables.shouldWrapValues = arguments.source.getShouldWrapValues();
        return this;
    }

    private any function identityColumnFormatter( required any column ) {
        return arguments.column;
    }

    private boolean function defaultShouldMaxRowsOverrideToAll( required numeric maxRows ) {
        return arguments.maxRows <= 0;
    }

    /**
     * Updates operator and combinator validation and invalidates any validator
     * created with the previous settings.
     */
    public QueryBuilder function setValidateOperatorsAndCombinators( required boolean state ) {
        variables.validateOperatorsAndCombinators = arguments.state;
        invalidateCollaborator( "QueryValidator" );
        return this;
    }

    /**
     * Updates duplicate select validation and invalidates any validator created
     * with the previous settings.
     */
    public QueryBuilder function setValidateDuplicateSelectColumns( required boolean state ) {
        variables.validateDuplicateSelectColumns = arguments.state;
        invalidateCollaborator( "QueryValidator" );
        return this;
    }

    /**
     * Updates queryExecute return type validation and invalidates any validator
     * created with the previous settings.
     */
    public QueryBuilder function setValidateQueryExecuteReturnType( required boolean state ) {
        variables.validateQueryExecuteReturnType = arguments.state;
        invalidateCollaborator( "QueryValidator" );
        return this;
    }

    /**
     * Resolves and caches an internal collaborator on first use.
     */
    package any function getCollaborator( required string name ) {
        if ( !variables.collaborators.keyExists( arguments.name ) ) {
            variables.collaborators[ arguments.name ] = arguments.name == "QueryValidator"
             ? getUtils().getSharedCollaborator(
                arguments.name,
                getValidateOperatorsAndCombinators(),
                getValidateDuplicateSelectColumns(),
                getValidateQueryExecuteReturnType()
            )
             : getUtils().getSharedCollaborator( arguments.name );
        }
        return variables.collaborators[ arguments.name ];
    }

    /**
     * Removes a cached collaborator after its configuration changes.
     */
    private void function invalidateCollaborator( required string name ) {
        if ( variables.keyExists( "collaborators" ) ) {
            variables.collaborators.delete( arguments.name );
        }
    }

    /**
     * Sets up the default values for a new builder instance.
     *
     * @return void
     */
    private void function setDefaultValues() {
        variables.attachedSnapshot = false;
        variables.clausesShared = false;
        variables.distinct = false;
        variables.aggregate = {};
        variables.columns = [ { "type": "simple", "value": "*" } ];
        variables.tableName = "";
        variables.forClause = javacast( "null", "" );
        variables.alias = "";
        variables.lockType = "none";
        variables.lockValue = "";
        variables.joins = [];
        variables.wheres = [];
        variables.groups = [];
        variables.havings = [];
        variables.unions = [];
        variables.orders = [];
        variables.commonTables = [];
        variables.limitValue = javacast( "null", "" );
        variables.offsetValue = javacast( "null", "" );
        variables.returning = [];
        variables.updates = {};
        variables.bindings = {
            "commonTables": [],
            "aggregate": [],
            "select": [],
            "from": [],
            "join": [],
            "where": [],
            "groupBy": [],
            "having": [],
            "orderBy": [],
            "union": [],
            "insert": [],
            "insertRaw": [],
            "update": []
        };
        variables.pretending = false;
        variables.queryLog = [];
        variables.shouldWrapValues = javacast( "null", "" );
        variables.grammarCompiledFrom = false;
        variables.grammarCompiledJoin = false;
    }

    /**
     * Sets the QueryBuilder to only pretend to execute queries.
     * Once set, it cannot be without getting a new builder instance
     * (like from `newQuery`, for example).
     */
    public QueryBuilder function pretend() {
        variables.pretending = true;
        return this;
    }

    /**
     * Returns whether this builder is collecting SQL instead of executing it.
     * This bridge is public so collaborators can operate on QueryBuilder subclasses.
     */
    public boolean function isPretending() {
        return variables.pretending;
    }

    /**
     * Returns the lazily instantiated validator for collaborators operating on
     * this builder or one of its subclasses.
     */
    public QueryValidator function getQueryValidator() {
        return getCollaborator( "QueryValidator" );
    }

    /**
     * Returns the lazily instantiated executor for collaborators operating on
     * this builder or one of its subclasses.
     */
    public QueryExecutor function getQueryExecutor() {
        return getCollaborator( "QueryExecutor" );
    }

    /**
     * Returns the lazily instantiated predicate builder. It is cached separately
     * because predicate validation remains the only general collaborator involved
     * in a basic WHERE clause.
     */
    package PredicateClause function getPredicateClause() {
        if ( !variables.keyExists( "predicateClause" ) ) {
            variables.predicateClause = getUtils().getSharedCollaborator( "PredicateClause" );
        }
        return variables.predicateClause;
    }

    /**
     * Resets the query builder instance.
     *
     * @return QueryBuilder
     */
    public QueryBuilder function reset() {
        var wasPretending = variables.pretending;
        setDefaultValues();
        variables.pretending = wasPretending;
        return this;
    }

    /**********************************************************************************************\
    |                                    SELECT clause functions                                   |
    \**********************************************************************************************/

    /**
     * Sets the DISTINCT flag for the query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function distinct( boolean state = true ) {
        setDistinct( arguments.state );

        return this;
    }

    /**
     * Sets a selection of columns to select from the query.
     *
     * @columns A single column, a list or columns (comma-separated), or an array of columns. Default: "*".
     *
     * Individual columns can contain fully-qualified names (i.e. "some_table.some_column"),
     * fully-qualified names with table aliases (i.e. "alias.some_column"),
     * and even set column aliases themselves (i.e. "some_column AS c")
     * Each value will be wrapped correctly, according to the database grammar being used.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function select( any columns = "*" ) {
        var newColumns = normalizeColumns( arguments.columns );

        if ( newColumns.isEmpty() ) {
            newColumns = [ { "type": "simple", "value": "*" } ];
        }
        var newBindings = extractColumnBindings( newColumns );
        clearBindings( only = [ "select" ] );
        variables.columns = newColumns;
        addPreparedBindings( newBindings, "select" );
        return this;
    }

    /**
     * Adds bindings carried by typed raw-expression and builder columns.
     * This bridge is public so collaborators can operate on QueryBuilder subclasses.
     */
    public void function addColumnBindings( required array columns, required string type ) {
        addPreparedBindings( extractColumnBindings( arguments.columns ), arguments.type );
    }

    /**
     * Normalizes bindings carried by typed raw-expression and builder columns.
     */
    public array function extractColumnBindings( required array columns ) {
        var bindings = [];
        for ( var column in arguments.columns ) {
            if ( column.type == "raw" ) {
                bindings.append( extractExpressionBindings( column.value ), true );
            } else if ( column.type == "builder" ) {
                bindings.append( column.value.getBindings(), true );
            }
        }
        return bindings;
    }

    public struct function mapToColumnType( required any column ) {
        if ( isSimpleValue( arguments.column ) ) {
            if ( getJsonPathStart( arguments.column ) ) {
                return jsonPath( column = arguments.column );
            }
            return { "type": "simple", "value": arguments.column };
        } else if ( getUtils().isExpression( arguments.column ) ) {
            return { "type": "raw", "value": getUtils().copyInputValue( arguments.column ) };
        } else if ( getUtils().isBuilder( arguments.column ) ) {
            return { "type": "builder", "value": arguments.column };
        } else if (
            isStruct( arguments.column ) && structKeyExists( arguments.column, "type" ) && structKeyExists(
                arguments.column,
                "value"
            )
        ) {
            return getUtils().copyInputValue( arguments.column );
        } else {
            throw(
                type = "QBInvalidColumn",
                message = "Invalid column type. Please file a bug on the qb repo.",
                extendedinfo = serializeJSON( arguments.column )
            );
        }
    }

    /**
     * Applies the configured formatter and type mapping without collection callbacks.
     */
    private array function normalizeColumns( required any columns ) {
        var normalizedColumns = [];
        for ( var column in normalizeToArray( arguments.columns, true ) ) {
            normalizedColumns.append( mapToColumnType( applyColumnFormatter( column ) ) );
        }
        return normalizedColumns;
    }

    /**
     * Builds raw expressions while assigning bindings only to the first expression.
     */
    private array function mapRawExpressions( required array expressions, required array bindings ) {
        var rawExpressions = [];
        for ( var i = 1; i <= arguments.expressions.len(); i++ ) {
            rawExpressions.append( raw( arguments.expressions[ i ], i == 1 ? arguments.bindings : [] ) );
        }
        return rawExpressions;
    }

    /**
     * Builds original/formatted column definitions for data modification statements.
     */
    private array function buildColumnDefinitions( required array columns, boolean sort = false ) {
        var definitions = [];
        for ( var column in arguments.columns ) {
            definitions.append( { "original": column, "formatted": unqualifyColumn( applyColumnFormatter( column ) ) } );
        }
        validateWriteColumns( definitions );
        if ( arguments.sort ) {
            definitions = sortColumnDefinitions( definitions );
        }
        return definitions;
    }

    /**
     * Only identifier syntax needs the dialect parser. Third-party grammars
     * that predate identifierMode keep the original list behavior.
     */
    public boolean function usesNativeIdentifiers() {
        return structKeyExists( variables.grammar, "getIdentifierMode" ) && variables.grammar.getIdentifierMode() == "native";
    }

    public boolean function hasDelimitedIdentifier( required string value ) {
        if ( !findOneOf( "'""[`", arguments.value ) || !usesNativeIdentifiers() ) {
            return false;
        }
        // Reject a literal before a comma, period or space can split it into separate names.
        if ( find( "'", arguments.value ) ) {
            variables.grammar.getIdentifierParser().validateLiteral( trim( arguments.value ) );
        }
        return findOneOf( """[`", arguments.value ) > 0;
    }

    /**
     * Retain delimiters for the grammar, stripping only the table qualifier.
     * Bulk inserts also use this method to derive their target columns.
     */
    public string function unqualifyColumn( required string value ) {
        if ( find( ".", arguments.value ) && hasDelimitedIdentifier( arguments.value ) ) {
            return variables.grammar.getIdentifierParser().lastPart( arguments.value );
        }
        return listLast( arguments.value, "." );
    }

    /**
     * Validate physical target names without changing the original binding keys.
     * A CFML struct would conflate mixed-case, explicitly quoted names.
     */
    public void function validateWriteColumns( required array definitions ) {
        if ( arguments.definitions.len() < 2 || !usesNativeIdentifiers() ) {
            return;
        }
        var originalKeys = {};
        var needsResolution = false;
        for ( var definition in arguments.definitions ) {
            if ( originalKeys.keyExists( definition.original ) ) {
                throw(
                    type = "DuplicateWriteColumn",
                    message = "Multiple input columns share the case-insensitive binding key [#definition.original#]."
                );
            }
            originalKeys[ definition.original ] = true;
            if ( !needsResolution ) {
                var formatted = isStruct( definition.formatted ) ? definition.formatted.value : definition.formatted;
                needsResolution = compare( formatted, definition.original ) != 0 || findOneOf( """[`", formatted ) > 0;
            }
        }
        // Distinct ordinary binding keys already passed a case-insensitive
        // uniqueness check. Only a formatter, qualifier or delimiter can merge them.
        if ( !needsResolution ) {
            return;
        }
        var seenNames = createObject( "java", "java.util.HashSet" ).init();
        for ( var definition in arguments.definitions ) {
            var columnName = isStruct( definition.formatted ) ? definition.formatted.value : definition.formatted;
            var physicalName = variables.grammar.prepareSchemaIdentifierForLookup( columnName );
            if ( seenNames.contains( physicalName ) ) {
                throw(
                    type = "DuplicateWriteColumn",
                    message = "Multiple input columns resolve to the same database column [#physicalName#]."
                );
            }
            seenNames.add( physicalName );
        }
    }

    /**
     * Sorts column definitions without allocating a comparator closure.
     */
    private array function sortColumnDefinitions( required array columns ) {
        for ( var i = 2; i <= arguments.columns.len(); i++ ) {
            var currentColumn = arguments.columns[ i ];
            var position = i - 1;
            while (
                position >= 1 &&
                compareNoCase( currentColumn.formatted, arguments.columns[ position ].formatted ) < 0
            ) {
                arguments.columns[ position + 1 ] = arguments.columns[ position ];
                position--;
            }
            arguments.columns[ position + 1 ] = currentColumn;
        }
        return arguments.columns;
    }

    /**
     * Converts formatted column names to grammar-ready typed definitions.
     */
    private void function typeColumnDefinitions( required array columns ) {
        for ( var column in arguments.columns ) {
            column.formatted = mapToColumnType( column.formatted );
        }
    }

    /**
     * Builds per-row bindings and their flattened execution-order equivalent.
     */
    private struct function buildInsertBindingData( required array values, required array columns ) {
        var queryUtils = getUtils();
        var rows = [];
        var flattened = [];
        for ( var value in arguments.values ) {
            var row = [];
            for ( var column in arguments.columns ) {
                var binding = queryUtils.extractBinding(
                    value.keyExists( column.original ) ? value[ column.original ] : javacast( "null", "" ),
                    variables.grammar
                );
                row.append( binding );
                if ( queryUtils.isNotExpression( binding ) ) {
                    flattened.append( binding );
                } else {
                    flattened.append( extractExpressionBindings( binding ), true );
                }
            }
            rows.append( row );
        }
        return { "rows": rows, "flattened": flattened };
    }

    private any function qualifyUpsertTargetColumn( required any column ) {
        if ( hasDelimitedIdentifier( arguments.column ) ) {
            return variables.grammar.getIdentifierParser().findOutside( arguments.column, "." )
             ? arguments.column
             : "qb_target.#arguments.column#";
        }
        if ( listLen( arguments.column, "." ) > 1 ) {
            return arguments.column;
        }
        return "qb_target.#arguments.column#";
    }


    /**
     * Adds a sub-select to the query.
     *
     * @alias The alias for the sub-select
     * @callback The callback or query to configure the sub-select.
     *
     * @returns qb.models.Query.QueryBuilder
     */
    public QueryBuilder function subSelect( required string alias, required any query ) {
        if ( isClosure( query ) || isCustomFunction( query ) ) {
            var callback = arguments.query;
            arguments.query = newQuery();
            callback( arguments.query );
        }
        arguments.query = getCollaborator( "QueryExecutor" ).snapshotBuilder( this, arguments.query );
        variables.columns.append( { "type": "builder", "value": arguments.query, "alias": arguments.alias } );
        addPreparedBindings( arguments.query.getBindings(), "select" );
        return this;
    }

    /**
     * Adds a selection of columns to the already selected columns.
     *
     * @columns A single column, a list or columns (comma-separated), or an array of columns.
     *
     * Individual columns can contain fully-qualified names (i.e. "some_table.some_column"),
     * fully-qualified names with table aliases (i.e. "alias.some_column"),
     * and even set column aliases themselves (i.e. "some_column AS c")
     * Each value will be wrapped correctly, according to the database grammar being used.
     * If no columns have been set, this column will overwrite the global "*".
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function addSelect( required any columns ) {
        var newColumns = normalizeColumns( arguments.columns );
        if ( newColumns.isEmpty() ) {
            return this;
        }
        var newBindings = extractColumnBindings( newColumns );
        var selectedColumns = variables.columns.isEmpty() ? [] : arraySlice( variables.columns, 1 );

        if (
            variables.columns.isEmpty() ||
            (
                variables.columns.len() == 1 && isSimpleValue( variables.columns[ 1 ].value ) && variables.columns[ 1 ].value == "*"
            )
        ) {
            selectedColumns = [];
        }

        arrayAppend( selectedColumns, newColumns, true );
        variables.columns = selectedColumns;
        addPreparedBindings( newBindings, "select" );
        return this;
    }

    /**
     * Adds an Expression or array of expressions to the already selected columns.
     *
     * @expression A raw query expression or array of expressions to add to the query.
     *
     * Individual columns can contain fully-qualified names (i.e. "some_table.some_column"),
     * fully-qualified names with table aliases (i.e. "alias.some_column"),
     * and even set column aliases themselves (i.e. "some_column AS c")
     * Each value will be wrapped correctly, according to the database grammar being used.
     * If no columns have been set, this column will overwrite the global "*".
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function selectRaw( required any expression, array bindings = [] ) {
        return addSelect( mapRawExpressions( arrayWrap( arguments.expression ), arguments.bindings ) );
    }

    /**
     * Clears out the selected columns for a query along with any configured select bindings.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function clearSelect() {
        variables.columns = [ { "type": "simple", "value": "*" } ];
        clearBindings( only = [ "select" ] );
        return this;
    }

    /**
     * Clears out the selected columns for a query along with any configured select bindings.
     * Then sets a selection of columns to select from the query.
     *
     * @columns A single column, a list or columns (comma-separated), or an array of columns. Default: "*".
     *
     * Individual columns can contain fully-qualified names (i.e. "some_table.some_column"),
     * fully-qualified names with table aliases (i.e. "alias.some_column"),
     * and even set column aliases themselves (i.e. "some_column AS c")
     * Each value will be wrapped correctly, according to the database grammar being used.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function reselect( any columns = "*" ) {
        return select( argumentCollection = arguments );
    }

    /**
     * Clears out the selected columns for a query along with any configured select bindings.
     * Then adds an Expression or array of expressions to the already selected columns.
     *
     * @expression A raw query expression or array of expressions to add to the query.
     *
     * Individual columns can contain fully-qualified names (i.e. "some_table.some_column"),
     * fully-qualified names with table aliases (i.e. "alias.some_column"),
     * and even set column aliases themselves (i.e. "some_column AS c")
     * Each value will be wrapped correctly, according to the database grammar being used.
     * If no columns have been set, this column will overwrite the global "*".
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function reselectRaw( required any expression, array bindings = [] ) {
        return select( mapRawExpressions( arrayWrap( arguments.expression ), arguments.bindings ) );
    }

    /********************************************************************************\
    |                             FROM clause functions                              |
    \********************************************************************************/

    /**
     * Sets the FROM table of the query.
     *
     * @from The name of the table or a Expression object from which the query is based.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function from( required any from ) {
        if ( isClosure( arguments.from ) || isCustomFunction( arguments.from ) ) {
            throw(
                type = "QBInvalidFrom",
                message = "To use a subquery as a table, use the `fromSub` method.  This is required because your derived table needs an alias."
            );
        }

        var fromBindings = [];
        if ( !isSimpleValue( arguments.from ) && getUtils().isExpression( arguments.from ) ) {
            fromBindings = extractExpressionBindings( arguments.from );
        }

        clearBindings( only = [ "from" ] );
        variables.grammarCompiledFrom = false;
        variables.alias = "";
        if ( isSimpleValue( arguments.from ) ) {
            parseIntoTableAndAlias( arguments.from );
        } else {
            variables.tableName = arguments.from;
            addPreparedBindings( fromBindings, "from" );
        }

        return this;
    }

    public QueryBuilder function clearFrom() {
        variables.tableName = "";
        variables.alias = "";
        variables.grammarCompiledFrom = false;
        clearBindings( only = [ "from" ] );
        return this;
    }

    public QueryBuilder function forRaw( required any expression ) {
        variables.forClause = raw( arguments.expression );
        return this;
    }

    private void function parseIntoTableAndAlias( required string table ) {
        var normalizedTable = trim( arguments.table );
        if ( hasDelimitedIdentifier( normalizedTable ) ) {
            var parts = variables.grammar.explodeTable( normalizedTable );
            variables.tableName = parts.table;
            variables.alias = parts.alias;
            return;
        }
        var aliasMatch = reFindNoCase(
            "^(.+?)\s+(?:AS\s+)?(\S+)\s*$",
            normalizedTable,
            1,
            true
        );
        variables.tableName = normalizedTable;
        if ( aliasMatch.pos.len() >= 3 && aliasMatch.pos[ 1 ] > 0 ) {
            variables.tableName = trim( mid( normalizedTable, aliasMatch.pos[ 2 ], aliasMatch.len[ 2 ] ) );
            variables.alias = trim( mid( normalizedTable, aliasMatch.pos[ 3 ], aliasMatch.len[ 3 ] ) );
        }
    }

    public QueryBuilder function withAlias( required any alias ) {
        if ( utils.isExpression( variables.tableName ) ) {
            throw( type = "QBInvalidFrom", message = "An alias cannot be added to a raw expression." );
        }

        var oldAlias = variables.alias;
        variables.alias = arguments.alias;

        renameAliases( ( oldAlias != "" ? oldAlias : variables.tableName ), arguments.alias );

        return this;
    }

    public void function renameAliases( required string oldAlias, required string newAlias ) {
        getCollaborator( "AliasRewriter" ).rewrite(
            builder = this,
            oldAlias = arguments.oldAlias,
            newAlias = arguments.newAlias
        );
    }

    /**
     * Sets the FROM table of the query.
     * Alias for `from`.
     *
     * @table The name of the table or a Expression object from which the query is based.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function table( required any table ) {
        return from( arguments.table );
    }

    /**
     * Sets the FROM table of the query using a string. This allows you to specify table hints, etc.
     * Alias for `fromRaw`.
     *
     * @from The string to use as the table.
     * @bindings Any bindings to use for the string.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function tableRaw( required string table, array bindings = [] ) {
        return this.table( raw( arguments.table, arguments.bindings ) );
    }

    /**
     * Sets the FROM table of the query using a string. This allows you to specify table hints, etc.
     *
     * @from The string to use as the table.
     * @bindings Any bindings to use for the string.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function fromRaw( required string from, array bindings = [] ) {
        return this.from( raw( arguments.from, arguments.bindings ) );
    }

    /**
     * Sets the FROM table of the query using a derived table.
     *
     * @alias The alias for the derived table
     * @input Either a QueryBuilder instance or a closure to define the derived query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function fromSub( required string alias, required any input ) {
        var commonTableState = getCollaborator( "QueryExecutor" ).captureCommonTableState( this );
        try {
            // since we have a callback, we generate a new query object and pass it into the callback
            if ( isClosure( arguments.input ) || isCustomFunction( arguments.input ) ) {
                var subquery = newQuery();
                arguments.input( subquery );
                // replace the original query builder with the results of the sub-query
                arguments.input = subquery;
            }

            return getCollaborator( "QueryExecutor" ).attachDerivedTable( this, arguments.input, arguments.alias );
        } catch ( any e ) {
            getCollaborator( "QueryExecutor" ).restoreCommonTableState( this, commonTableState );
            rethrow;
        }
    }

    /*******************************************************************************\
    |                               LOCK functions                                  |
    \*******************************************************************************/

    /**
     * Adds a custom lock directive to the query.
     *
     * @value The custom lock directive to add to the query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function lock( required string value ) {
        variables.lockType = "custom";
        variables.lockValue = arguments.value;
        return this;
    }

    /**
     * Adds a nolock directive to the query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function noLock() {
        variables.lockType = "nolock";
        variables.lockValue = "";
        return this;
    }

    /**
     * Adds a shared lock directive to the query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function sharedLock() {
        variables.lockType = "shared";
        variables.lockValue = "";
        return this;
    }

    /**
     * Adds a lock for update directive to the query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function lockForUpdate( boolean skipLocked = false ) {
        variables.lockType = arguments.skipLocked ? "updateSkipLocked" : "update";
        variables.lockValue = "";
        return this;
    }

    /**
     * Clears any lock directive on the query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function clearLock() {
        variables.lockType = "none";
        variables.lockValue = "";
        return this;
    }

    /*******************************************************************************\
    |                            JOIN clause functions                              |
    \*******************************************************************************/

    /**
     * Creates a new join clause and returns it to use later.
     *
     * @table The table name to join to.
     * @type The type of join to perform.
     *
     * @returns qb.models.Query.JoinClause
     */
    public JoinClause function newJoin( required any table, string type = "inner" ) {
        arguments.builder = this;
        return getCollaborator( "JoinClauseManager" ).newJoin( argumentCollection = arguments );
    }

    /**
     * Adds an INNER JOIN to another table.
     *
     * For simple joins, this specifies a column on which to join the two tables.
     * For complex joins, a closure can be passed to `first`.
     * This allows multiple `on` and `where` conditions to be applied to the join.
     *
     * @table The table/expression to join to the query.
     * @first The first column in the join's `on` statement. This alternatively can be a closure that will be passed a JoinClause for complex joins. Passing a closure ignores all subsequent parameters.
     * @operator The boolean operator for the join clause. Default: "=".
     * @second The second column in the join's `on` statement.
     * @type The type of the join. Default: "inner".  Passing this as an argument is discouraged for readability.  Use the dedicated methods like `leftJoin` and `rightJoin` where possible.
     * @where Sets if the value of `second` should be interpreted as a column or a value.  Passing this as an argument is discouraged.  Use the dedicated `joinWhere` or a join closure where possible.
     * @preventDuplicateJoins Introspects the builder for a join matching the join we're trying to add. If a match is found, disregards this request. Defaults to moduleSetting or qb setting
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function join(
        required any table,
        any first,
        string operator = "=",
        string second,
        string type = "inner",
        boolean where = false,
        boolean preventDuplicateJoins = this.getPreventDuplicateJoins()
    ) {
        arguments.builder = this;
        return getCollaborator( "JoinClauseManager" ).join( argumentCollection = arguments );
    }

    /**
     * Adds a FULL JOIN to another table.
     *
     * For simple joins, this specifies a column on which to join the two tables.
     * For complex joins, a closure can be passed to `first`.
     * This allows multiple `on` and `where` conditions to be applied to the join.
     *
     * @table The table/expression to join to the query.
     * @first The first column in the join's `on` statement. This alternatively can be a closure that will be passed a JoinClause for complex joins. Passing a closure ignores all subsequent parameters.
     * @operator The boolean operator for the join clause. Default: "=".
     * @second The second column in the join's `on` statement.
     * @where Sets if the value of `second` should be interpreted as a column or a value.  Passing this as an argument is discouraged.  Use the dedicated `joinWhere` or a join closure where possible.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function fullJoin(
        required any table,
        any first,
        string operator,
        string second,
        boolean where
    ) {
        arguments.type = "full";
        return join( argumentCollection = arguments );
    }

    /**
     * Adds a FULL JOIN to another table.
     *
     * For simple joins, this specifies a column on which to join the two tables.
     * For complex joins, a closure can be passed to `first`.
     * This allows multiple `on` and `where` conditions to be applied to the join.
     *
     * @table The table/expression to join to the query.
     * @first The first column in the join's `on` statement. This alternatively can be a closure that will be passed a JoinClause for complex joins. Passing a closure ignores all subsequent parameters.
     * @operator The boolean operator for the join clause. Default: "=".
     * @second The second column in the join's `on` statement.
     * @where Sets if the value of `second` should be interpreted as a column or a value.  Passing this as an argument is discouraged.  Use the dedicated `joinWhere` or a join closure where possible.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function fullOuterJoin(
        required any table,
        any first,
        string operator,
        string second,
        boolean where
    ) {
        arguments.type = "full outer";
        return join( argumentCollection = arguments );
    }

    /**
     * Adds a LEFT JOIN to another table.
     *
     * For simple joins, this specifies a column on which to join the two tables.
     * For complex joins, a closure can be passed to `first`.
     * This allows multiple `on` and `where` conditions to be applied to the join.
     *
     * @table The table/expression to join to the query.
     * @first The first column in the join's `on` statement. This alternatively can be a closure that will be passed a JoinClause for complex joins. Passing a closure ignores all subsequent parameters.
     * @operator The boolean operator for the join clause. Default: "=".
     * @second The second column in the join's `on` statement.
     * @where Sets if the value of `second` should be interpreted as a column or a value.  Passing this as an argument is discouraged.  Use the dedicated `joinWhere` or a join closure where possible.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function leftJoin(
        required any table,
        any first,
        string operator,
        string second,
        boolean where
    ) {
        arguments.type = "left";
        return join( argumentCollection = arguments );
    }

    /**
     * Adds a LEFT OUTER JOIN to another table.
     *
     * For simple joins, this specifies a column on which to join the two tables.
     * For complex joins, a closure can be passed to `first`.
     * This allows multiple `on` and `where` conditions to be applied to the join.
     *
     * @table The table/expression to join to the query.
     * @first The first column in the join's `on` statement. This alternatively can be a closure that will be passed a JoinClause for complex joins. Passing a closure ignores all subsequent parameters.
     * @operator The boolean operator for the join clause. Default: "=".
     * @second The second column in the join's `on` statement.
     * @where Sets if the value of `second` should be interpreted as a column or a value.  Passing this as an argument is discouraged.  Use the dedicated `joinWhere` or a join closure where possible.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function leftOuterJoin(
        required any table,
        any first,
        string operator,
        string second,
        boolean where
    ) {
        arguments.type = "left outer";
        return join( argumentCollection = arguments );
    }

    /**
     * Adds a RIGHT JOIN to another table.
     *
     * For simple joins, this specifies a column on which to join the two tables.
     * For complex joins, a closure can be passed to `first`.
     * This allows multiple `on` and `where` conditions to be applied to the join.
     *
     * @table The table/expression to join to the query.
     * @first The first column in the join's `on` statement. This alternatively can be a closure that will be passed a JoinClause for complex joins. Passing a closure ignores all subsequent parameters.
     * @operator The boolean operator for the join clause. Default: "=".
     * @second The second column in the join's `on` statement.
     * @where Sets if the value of `second` should be interpreted as a column or a value.  Passing this as an argument is discouraged.  Use the dedicated `joinWhere` or a join closure where possible.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function rightJoin(
        required any table,
        any first,
        string operator,
        string second,
        boolean where
    ) {
        arguments.type = "right";
        return join( argumentCollection = arguments );
    }

    /**
     * Adds a RIGHT OUTER JOIN to another table.
     *
     * For simple joins, this specifies a column on which to join the two tables.
     * For complex joins, a closure can be passed to `first`.
     * This allows multiple `on` and `where` conditions to be applied to the join.
     *
     * @table The table/expression to join to the query.
     * @first The first column in the join's `on` statement. This alternatively can be a closure that will be passed a JoinClause for complex joins. Passing a closure ignores all subsequent parameters.
     * @operator The boolean operator for the join clause. Default: "=".
     * @second The second column in the join's `on` statement.
     * @where Sets if the value of `second` should be interpreted as a column or a value.  Passing this as an argument is discouraged.  Use the dedicated `joinWhere` or a join closure where possible.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function rightOuterJoin(
        required any table,
        any first,
        string operator,
        string second,
        boolean where
    ) {
        arguments.type = "right outer";
        return join( argumentCollection = arguments );
    }

    /**
     * Adds a CROSS JOIN to another table.
     *
     * For simple joins, this joins one table to another in a cross join.
     * For complex joins, a closure can be passed to `first`.
     * This allows multiple `on` and `where` conditions to be applied to the join.
     *
     * @table The table/expression to join to the query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function crossJoin( required any table ) {
        arguments.builder = this;
        return getCollaborator( "JoinClauseManager" ).crossJoin( argumentCollection = arguments );
    }

    /**
     * Adds an INNER JOIN to another table using a raw string.
     *
     * For simple joins, this specifies a column on which to join the two tables.
     * For complex joins, a closure can be passed to `first`.
     * This allows multiple `on` and `where` conditions to be applied to the join.
     *
     * @table The expression to join to the query.
     * @first The first column in the join's `on` statement. This alternatively can be a closure that will be passed a JoinClause for complex joins. Passing a closure ignores all subsequent parameters.
     * @operator The boolean operator for the join clause. Default: "=".
     * @second The second column in the join's `on` statement.
     * @type The type of the join. Default: "inner".  Passing this as an argument is discouraged for readability.  Use the dedicated methods like `leftJoin` and `rightJoin` where possible.
     * @where Sets if the value of `second` should be interpreted as a column or a value.  Passing this as an argument is discouraged.  Use the dedicated `joinWhere` or a join closure where possible.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function joinRaw(
        required string table,
        required any first,
        string operator = "=",
        string second,
        string type = "inner",
        boolean where = false
    ) {
        // use the raw SQL
        arguments.table = raw( arguments.table );

        return join( argumentCollection = arguments );
    }

    /**
     * Adds a LEFT JOIN to another table using a raw string.
     *
     * For simple joins, this specifies a column on which to join the two tables.
     * For complex joins, a closure can be passed to `first`.
     * This allows multiple `on` and `where` conditions to be applied to the join.
     *
     * @table The expression to join to the query.
     * @first The first column in the join's `on` statement. This alternatively can be a closure that will be passed a JoinClause for complex joins. Passing a closure ignores all subsequent parameters.
     * @operator The boolean operator for the join clause. Default: "=".
     * @second The second column in the join's `on` statement.
     * @where Sets if the value of `second` should be interpreted as a column or a value.  Passing this as an argument is discouraged.  Use the dedicated `joinWhere` or a join closure where possible.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function leftJoinRaw(
        required string table,
        any first,
        string operator,
        string second,
        boolean where
    ) {
        arguments.type = "left";
        return joinRaw( argumentCollection = arguments );
    }

    /**
     * Adds a RIGHT JOIN to another table using a raw string.
     *
     * For simple joins, this specifies a column on which to join the two tables.
     * For complex joins, a closure can be passed to `first`.
     * This allows multiple `on` and `where` conditions to be applied to the join.
     *
     * @table The /expression to join to the query.
     * @first The first column in the join's `on` statement. This alternatively can be a closure that will be passed a JoinClause for complex joins. Passing a closure ignores all subsequent parameters.
     * @operator The boolean operator for the join clause. Default: "=".
     * @second The second column in the join's `on` statement.
     * @where Sets if the value of `second` should be interpreted as a column or a value.  Passing this as an argument is discouraged.  Use the dedicated `joinWhere` or a join closure where possible.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function rightJoinRaw(
        required string table,
        any first,
        string operator,
        string second,
        boolean where
    ) {
        arguments.type = "right";
        return joinRaw( argumentCollection = arguments );
    }

    /**
     * Adds a CROSS JOIN to another table using a raw string.
     *
     * For simple joins, this joins one table to another in a cross join.
     * For complex joins, a closure can be passed to `first`.
     * This allows multiple `on` and `where` conditions to be applied to the join.
     *
     * @table The expression to join to the query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function crossJoinRaw( required string table ) {
        arguments.builder = this;
        return getCollaborator( "JoinClauseManager" ).crossJoinRaw( argumentCollection = arguments );
    }

    /**
     * Adds an INNER JOIN from a derived table to another table.
     *
     * For simple joins, this specifies a column on which to join the two tables.
     * For complex joins, a closure can be passed to `first`.
     * This allows multiple `on` and `where` conditions to be applied to the join.
     *
     * @alias The alias for the derived table
     * @input Either a QueryBuilder instance or a closure to define the derived query.
     * @first The first column in the join's `on` statement. This alternatively can be a closure that will be passed a JoinClause for complex joins. Passing a closure ignores all subsequent parameters.
     * @operator The boolean operator for the join clause. Default: "=".
     * @second The second column in the join's `on` statement.
     * @type The type of the join. Default: "inner".  Passing this as an argument is discouraged for readability.  Use the dedicated methods like `leftJoin` and `rightJoin` where possible.
     * @where Sets if the value of `second` should be interpreted as a column or a value.  Passing this as an argument is discouraged.  Use the dedicated `joinWhere` or a join closure where possible.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function joinSub(
        required string alias,
        required any input,
        required any first,
        string operator = "=",
        string second,
        string type = "inner",
        boolean where = false
    ) {
        arguments.builder = this;
        return getCollaborator( "JoinClauseManager" ).joinSub( argumentCollection = arguments );
    }

    private function outerOrCrossApply( required string name, required string type, required tableLikeSource ) {
        arguments.builder = this;
        return getCollaborator( "JoinClauseManager" ).applyJoin( argumentCollection = arguments );
    }

    public function outerApply( required string name, required any tableDef ) {
        return outerOrCrossApply( name = name, type = "outer apply", tableLikeSource = tableDef );
    }

    public function crossApply( required string name, required any tableDef ) {
        return outerOrCrossApply( name = name, type = "cross apply", tableLikeSource = tableDef );
    }

    /**
     * Adds a LEFT JOIN from a derived table to another table.
     *
     * For simple joins, this specifies a column on which to join the two tables.
     * For complex joins, a closure can be passed to `first`.
     * This allows multiple `on` and `where` conditions to be applied to the join.
     *
     * @alias The alias for the derived table
     * @input Either a QueryBuilder instance or a closure to define the derived query.
     * @first The first column in the join's `on` statement. This alternatively can be a closure that will be passed a JoinClause for complex joins. Passing a closure ignores all subsequent parameters.
     * @operator The boolean operator for the join clause. Default: "=".
     * @second The second column in the join's `on` statement.
     * @where Sets if the value of `second` should be interpreted as a column or a value.  Passing this as an argument is discouraged.  Use the dedicated `joinWhere` or a join closure where possible.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function leftJoinSub(
        required any alias,
        required any input,
        any first,
        string operator,
        string second,
        boolean where
    ) {
        arguments.type = "left";
        return joinSub( argumentCollection = arguments );
    }

    /**
     * Adds a RIGHT JOIN from a derived table to another table.
     *
     * For simple joins, this specifies a column on which to join the two tables.
     * For complex joins, a closure can be passed to `first`.
     * This allows multiple `on` and `where` conditions to be applied to the join.
     *
     * @alias The alias for the derived table
     * @input Either a QueryBuilder instance or a closure to define the derived query.
     * @first The first column in the join's `on` statement. This alternatively can be a closure that will be passed a JoinClause for complex joins. Passing a closure ignores all subsequent parameters.
     * @operator The boolean operator for the join clause. Default: "=".
     * @second The second column in the join's `on` statement.
     * @where Sets if the value of `second` should be interpreted as a column or a value.  Passing this as an argument is discouraged.  Use the dedicated `joinWhere` or a join closure where possible.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function rightJoinSub(
        required any alias,
        required any input,
        any first,
        string operator,
        string second,
        boolean where
    ) {
        arguments.type = "right";
        return joinSub( argumentCollection = arguments );
    }

    /**
     * Adds a CROSS JOIN from a derived table to another table.
     *
     * For simple joins, this joins one table to another in a cross join.
     * For complex joins, a closure can be passed to `first`.
     * This allows multiple `on` and `where` conditions to be applied to the join.
     *
     * @alias The alias for the derived table
     * @input Either a QueryBuilder instance or a closure to define the derived query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function crossJoinSub( required any alias, required any input ) {
        arguments.builder = this;
        return getCollaborator( "JoinClauseManager" ).crossJoinSub( argumentCollection = arguments );
    }

    /**
     * Adds a JOIN to another table based on a `WHERE` clause instead of an `ON` clause.
     *
     * `where` clauses introduce parameters and parameter bindings
     * whereas `on` clauses join between columns and don't need parameter bindings.
     *
     * For simple joins, this specifies a column on which to join the two tables.
     * For complex joins, a closure can be passed to `first`.
     * This allows multiple `on` and `where` conditions to be applied to the join.
     *
     * @table The table/expression to join to the query.
     * @first The first column in the join's `on` statement. This alternatively can be a closure that will be passed a JoinClause for complex joins. Passing a closure ignores all subsequent parameters.
     * @operator The boolean operator for the join clause. Default: "=".
     * @second The second column in the join's `on` statement.
     * @type The type of the join. Default: "inner".  Passing this as an argument is discouraged for readability.  Use the dedicated methods like `leftJoin` and `rightJoin` where possible.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function joinWhere(
        required any table,
        required any first,
        string operator,
        string second,
        string type = "inner"
    ) {
        arguments.where = true;
        return join( argumentCollection = arguments );
    }


    /*******************************************************************************\
    |                            MATCHING utility functions                         |
    \*******************************************************************************/

    /**
     * Returns true if the specified QB/JoinClause instance matches this one exactly
     * Relies on QueryUtils' structCompare and arrayCompare for most checks, but for JOINs and UNIONs and COMMONTABLES does recursive qb instance checking
     * CHECKS TYPE, TABLE, DISTINCT, AGGREGATE, WHEREs, GROUPS, HAVINGS, ORDERS, UNIONS, COMMONTABLES, LIMITVALUE, OFFSETVALUE, and UPDATES
     * @otherQB QueryBuilder or JoinClause
     * @returns boolean
     */

    public boolean function isEqualTo( required otherQB ) {
        // compare simple values, structs, and arrays
        if (
            !this
                .getUtils()
                .structCompare( this.getMementoForComparison(), arguments.otherQB.getMementoForComparison() )
        ) {
            return false;
        }

        // if there are any JOINs or UNIONs or COMMONTABLES, we have to compare QB to QB, along with some metadata
        if ( variables.joins.len() || arguments.otherQB.getJoins().len() ) {
            if ( variables.joins.len() != arguments.otherQB.getJoins().len() ) {
                return false;
            }
            for ( var i = 1; i <= variables.joins.len(); i++ ) {
                if ( !variables.joins[ i ].isEqualTo( arguments.otherQB.getJoins()[ i ] ) ) {
                    return false;
                }
            }
        }

        if ( variables.unions.len() || arguments.otherQB.getUnions().len() ) {
            if ( variables.unions.len() != arguments.otherQB.getUnions().len() ) {
                return false;
            }
            for ( var i = 1; i <= variables.unions.len(); i++ ) {
                if (
                    variables.unions[ i ][ "ALL" ] != arguments.otherQB.getUnions()[ i ][ "ALL" ] ||
                    !variables.unions[ i ][ "QUERY" ].isEqualTo( arguments.otherQB.getUnions()[ i ][ "QUERY" ] )
                ) {
                    return false;
                }
            }
        }

        if ( variables.commonTables.len() || arguments.otherQB.getCommonTables().len() ) {
            if ( variables.commonTables.len() != arguments.otherQB.getCommonTables().len() ) {
                return false;
            }
            for ( var i = 1; i <= variables.commonTables.len(); i++ ) {
                var commonTable = variables.commonTables[ i ];
                if (
                    !getUtils().arrayCompare(
                        commonTable[ "COLUMNS" ],
                        arguments.otherQB.getCommonTables()[ i ][ "COLUMNS" ]
                    ) ||
                    !getUtils().structCompare(
                        commonTable[ "NAME" ],
                        arguments.otherQB.getCommonTables()[ i ][ "NAME" ]
                    ) ||
                    commonTable[ "RECURSIVE" ] != arguments.otherQB.getCommonTables()[ i ][ "RECURSIVE" ] ||
                    !commonTable[ "QUERY" ].isEqualTo( arguments.otherQB.getCommonTables()[ i ][ "QUERY" ] )
                ) {
                    return false;
                }
            }
        }

        return true;
    }

    /**
     * Returns a memento of the QB object for the purpose of comparing it to other QB objects (particularly joins)
     * Retrieves attributes that only have simple values, structs, or arrays of simple values; won't compare a QB to a QB
     * @return struct
     */

    public struct function getMementoForComparison() {
        var memento = {
            "distinct": variables.distinct,
            "aggregate": variables.aggregate,
            "columns": variables.columns,
            "wheres": variables.wheres,
            "groups": variables.groups,
            "havings": variables.havings,
            "orders": variables.orders,
            "limitValue": ( isNull( this.getLimitvalue() ) ? "" : this.getLimitValue() ),
            "offsetValue": ( isNull( this.getOffsetValue() ) ? "" : this.getOffsetvalue() ),
            "updates": variables.updates
        };

        if ( !isJoin() ) {
            memento[ "alias" ] = variables.alias;
            if ( !isCustomFunction( variables.tableName ) ) {
                if ( getUtils().isExpression( getTableName() ) ) {
                    memento[ "from" ] = getTableName().getSQL();
                    memento[ "fromBindings" ] = getTableName().getBindings();
                } else if ( getUtils().isBuilder( getTableName() ) ) {
                    memento[ "from" ] = getTableName().toSQL();
                } else {
                    memento[ "from" ] = getTableName();
                }
            }
        } else {
            memento[ "type" ] = variables.type;
            memento[ "lateralRawExpression" ] = getLateralRawExpression();
            memento[ "lateralBindings" ] = getLateralBindings();
            if ( !isCustomFunction( getTable() ) ) {
                if ( getUtils().isExpression( getTable() ) ) {
                    memento[ "table" ] = getTable().getSQL();
                    memento[ "tableBindings" ] = getTable().getBindings();
                } else if ( getUtils().isBuilder( getTable() ) ) {
                    memento[ "table" ] = getTable().toSQL();
                } else {
                    memento[ "table" ] = getTable();
                }
            }
        }

        return memento;
    }

    /*******************************************************************************\
    |                            WHERE clause functions                             |
    \*******************************************************************************/

    /**
     * Adds a WHERE clause to the query.
     *
     * @column The name of the column with which to constrain the query. A closure can be passed to begin a nested where statement.
     * @operator The operator to use for the constraint (i.e. "=", "<", ">=", etc.).  A value can be passed as the `operator` and the `value` left null as a shortcut for equals (e.g. where( "column", 1 ) == where( "column", "=", 1 ) ).
     * @value The value with which to constrain the column.  An expression (`builder.raw()`) can be passed as well.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function where(
        column,
        operator,
        value,
        string combinator = "and"
    ) {
        arguments.builder = this;
        return getPredicateClause().where( argumentCollection = arguments );
    }

    /**
     * Adds a WHERE clause to the query.
     * Alias for `where`.
     *
     * @column The name of the column with which to constrain the query. A closure can be passed to begin a nested where statement.
     * @operator The operator to use for the constraint (i.e. "=", "<", ">=", etc.).  A value can be passed as the `operator` and the `value` left null as a shortcut for equals (e.g. where( "column", 1 ) == where( "column", "=", 1 ) ).
     * @value The value with which to constrain the column.  An expression (`builder.raw()`) can be passed as well.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function andWhere( column, operator, value ) {
        arguments.combinator = "and";
        return where( argumentCollection = arguments );
    }

    /**
     * Adds an OR WHERE clause to the query.
     *
     * @column The name of the column with which to constrain the query. A closure can be passed to begin a nested where statement.
     * @operator The operator to use for the constraint (i.e. "=", "<", ">=", etc.).  A value can be passed as the `operator` and the `value` left null as a shortcut for equals (e.g. where( "column", 1 ) == where( "column", "=", 1 ) ).
     * @value The value with which to constrain the column.  An expression (`builder.raw()`) can be passed as the value as well.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function orWhere( column, operator, value ) {
        arguments.combinator = "or";
        return where( argumentCollection = arguments );
    }

    /**
     * Adds a WHERE IN clause to the query.
     *
     * @column The name of the column with which to constrain the query. A closure can be passed to begin a nested where statement.
     * @values The values with which to constrain the column. An expression (`builder.raw()`) can be passed as any of the values as well.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     * @negate False for IN, True for NOT IN. Default: false.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function whereIn(
        column,
        values,
        combinator = "and",
        negate = false
    ) {
        arguments.builder = this;
        return getPredicateClause().whereIn( argumentCollection = arguments );
    }

    /**
     * Adds a WHERE IN clause that serializes all values into one bound parameter.
     * The active grammar determines how the parameter is expanded into rows.
     *
     * @column The name of the column with which to constrain the query.
     * @values The values to serialize into the single bound parameter.
     * @sqlType The database SQL type to use for each expanded value. Inferred from the values when omitted.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     * @negate False for IN, True for NOT IN. Default: false.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function whereInBulk(
        required column,
        required values,
        any sqlType = javacast( "null", "" ),
        string combinator = "and",
        boolean negate = false
    ) {
        arguments.builder = this;
        return getPredicateClause().whereInBulk( argumentCollection = arguments );
    }

    /**
     * Adds a WHERE NOT IN clause that serializes all values into one bound parameter.
     *
     * @column The name of the column with which to constrain the query.
     * @values The values to serialize into the single bound parameter.
     * @sqlType The database SQL type to use for each expanded value. Inferred from the values when omitted.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function whereNotInBulk(
        required column,
        required values,
        any sqlType = javacast( "null", "" ),
        string combinator = "and"
    ) {
        arguments.negate = true;
        return whereInBulk( argumentCollection = arguments );
    }

    /**
     * Adds a WHERE NOT IN clause to the query.
     *
     * @column The name of the column with which to constrain the query. A closure can be passed to begin a nested where statement.
     * @values The values with which to constrain the column. An expression (`builder.raw()`) can be passed as any of the values as well.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function whereNotIn( column, values, combinator = "and" ) {
        arguments.negate = true;
        return whereIn( argumentCollection = arguments );
    }

    /**
     * Adds a raw SQL statement to the WHERE clauses.
     *
     * @sql The raw SQL to add to the query.
     * @whereBindings Any bindings needed for the raw SQL. Default: [].
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function whereRaw( required string sql, array whereBindings = [], string combinator = "and" ) {
        arguments.builder = this;
        return getPredicateClause().whereRaw( argumentCollection = arguments );
    }

    /**
     * Adds a WHERE clause to the query comparing two columns
     *
     * @first The name of the first column to compare.
     * @operator The operator to use for the constraint (i.e. "=", "<", ">=", etc.).  A value can be passed as the `operator` and the `second` left null as a shortcut for equals (e.g. whereColumn( "columnA", "columnB" ) == where( "column", "=", "columnB" ) ).
     * @second The name of the second column to compare.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function whereColumn(
        required first,
        operator,
        second,
        string combinator = "and"
    ) {
        arguments.builder = this;
        return getPredicateClause().whereColumn( argumentCollection = arguments );
    }

    /**
     * Adds a WHERE EXISTS clause to the query.
     *
     * @callback A callback to specify the query for the EXISTS clause.  It will be passed a query as the only argument.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     * @negate False for EXISTS, True for NOT EXISTS. Default: false.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function whereExists( query, combinator = "and", negate = false ) {
        arguments.builder = this;
        return getPredicateClause().whereExists( argumentCollection = arguments );
    }

    /**
     * Adds a WHERE NOT EXISTS clause to the query.
     *
     * @callback A callback to specify the query for the EXISTS clause.  It will be passed a query as the only argument.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function whereNotExists( query, combinator = "and" ) {
        arguments.negate = true;
        return whereExists( argumentCollection = arguments );
    }

    /**
     * Adds a nested where statement to the query. (Basically adding parenthesis to the statements in the nested section.)
     * The public api to create a nested WHERE statement is by passing a callback as the first parameter to `where`.
     *
     * @callback The callback that contains the nested query logic.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function whereNested( required callback, combinator = "and" ) {
        arguments.builder = this;
        return getPredicateClause().whereNested( argumentCollection = arguments );
    }

    /**
     * Adds the bindings for a nested WHERE statment to the current query.
     *
     * @query The query to add as a nested WHERE statement
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function addNestedWhereQuery( required QueryBuilder query, string combinator = "and" ) {
        arguments.builder = this;
        return getPredicateClause().addNestedWhereQuery( argumentCollection = arguments );
    }

    /**
     * Creates a new query scoped to the same table as the current query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function forNestedWhere() {
        return getPredicateClause().forNestedWhere( this );
    }

    /**
     * Adds a WHERE NULL clause to the query.
     *
     * @column The name of the column to check if it is NULL.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     * @negate False for NULL, True for NOT NULL. Default: false.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function whereNull( column, combinator = "and", negate = false ) {
        arguments.builder = this;
        return getPredicateClause().whereNull( argumentCollection = arguments );
    }

    /**
     * Adds a WHERE NULL clause with a subselect to the query.
     *
     * @query The builder instance or closure to apply.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     * @negate False for NULL, True for NOT NULL. Default: false.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function whereNullSub( query, combinator = "and", negate = false ) {
        arguments.builder = this;
        return getPredicateClause().whereNullSub( argumentCollection = arguments );
    }

    /**
     * Adds a WHERE NOT NULL clause to the query.
     *
     * @column The name of the column to check if it is NULL.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function whereNotNull( column, combinator = "and" ) {
        arguments.negate = true;
        return whereNull( argumentCollection = arguments );
    }

    /**
     * Adds a WHERE BETWEEN clause to the query.
     *
     * @column The name of the column with which to constrain the query.
     * @start The beginning value of the BETWEEN statement.
     * @end The end value of the BETWEEN statement.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     * @negate False for BETWEEN, True for NOT BETWEEN. Default: false.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function whereBetween(
        column,
        start,
        end,
        combinator = "and",
        negate = false
    ) {
        arguments.builder = this;
        return getPredicateClause().whereBetween( argumentCollection = arguments );
    }

    /**
     * Adds a WHERE NOT BETWEEN clause to the query.
     *
     * @column The name of the column with which to constrain the query.
     * @start The beginning value of the BETWEEN statement.
     * @end The end value of the BETWEEN statement.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function whereNotBetween( column, start, end, combinator ) {
        arguments.negate = true;
        return whereBetween( argumentCollection = arguments );
    }

    /**
     * Adds a WHERE LIKE clause to the query.
     *
     * @column The name of the column with which to constrain the query.
     * @value The value with which to constrain the column.  An expression (`builder.raw()`) can be passed as well.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function whereLike( column, value, string combinator = "and" ) {
        arguments.operator = "like";
        return where( argumentCollection = arguments );
    }

    /**
     * Adds a WHERE NOT LIKE clause to the query.
     *
     * @column The name of the column with which to constrain the query.
     * @value The value with which to constrain the column.  An expression (`builder.raw()`) can be passed as well.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function whereNotLike( column, value, string combinator = "and" ) {
        arguments.operator = "not like";
        return where( argumentCollection = arguments );
    }

    /*******************************************************************************\
    |         GROUP BY / HAVING / ORDER BY / LIMIT / OFFSET clause functions        |
    \*******************************************************************************/

    /**
     * Add a group by clause to the query.
     * `groupBy` allows three ways to specify the grouping columns:
     * - a comma-separated list
     * - an array
     * - variadic arguments
     * All the columns passed this way will be individually added to the query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function groupBy( required groups ) {
        var groupBys = normalizeColumns( arguments.groups );
        var groupBindings = extractColumnBindings( groupBys );
        variables.groups.append( groupBys, true );
        addPreparedBindings( groupBindings, "groupBy" );
        return this;
    }

    /**
     * Add a having clause to a query.
     *
     * @column The column with which to constrain the having clause. An expression (`builder.raw()`) can be passed as well.
     * @operator The operator to use for the constraint (i.e. "=", "<", ">=", etc.).  A value can be passed as the `operator` and the `value` left null as a shortcut for equals (e.g. where( "column", 1 ) == where( "column", "=", 1 ) ).
     * @value The value with which to constrain the column.  An expression (`builder.raw()`) can be passed as well.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function having(
        column,
        operator,
        value,
        string combinator = "and"
    ) {
        arguments.builder = this;
        return getPredicateClause().having( argumentCollection = arguments );
    }

    /**
     * Add a having clause to a query.
     *
     * @column The SQL to use as the raw expression.
     * @bindings Any bindings used in the raw expression.
     * @combinator The boolean combinator for the clause (e.g. "and" or "or"). Default: "and"
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function havingRaw( required string column, array bindings = [], string combinator = "and" ) {
        return having( column = raw( arguments.column, arguments.bindings ), combinator = arguments.combinator );
    }

    /**
     * Add a and having clause to a query.
     *
     * @column   The column with which to constrain the having clause.
     *           An expression (`builder.raw()`) can be passed as well.
     * @operator The operator to use for the constraint (i.e. "=", "<", ">=", etc.).
     *           A value can be passed as the `operator` and the `value` left
     *           null as a shortcut for equals
     *           (e.g. where( "column", 1 ) == where( "column", "=", 1 ) ).
     * @value    The value with which to constrain the column.
     *           An expression (`builder.raw()`) can be passed as well.
     *
     * @return   qb.models.Query.QueryBuilder
     */
    public QueryBuilder function andHaving( column, operator, value ) {
        arguments.combinator = "and";
        return having( argumentCollection = arguments );
    }

    /**
     * Add a or having clause to a query.
     *
     * @column   The column with which to constrain the having clause. An expression (`builder.raw()`) can be passed as well.
     * @operator The operator to use for the constraint (i.e. "=", "<", ">=", etc.).  A value can be passed as the `operator` and the `value` left null as a shortcut for equals (e.g. where( "column", 1 ) == where( "column", "=", 1 ) ).
     * @value    The value with which to constrain the column.  An expression (`builder.raw()`) can be passed as well.
     *
     * @return   qb.models.Query.QueryBuilder
     */
    public QueryBuilder function orHaving( column, operator, value ) {
        arguments.combinator = "or";
        return having( argumentCollection = arguments );
    }

    /**
     * Add an order by clause to the query.  To order by multiple columns, call `orderBy` multiple times.
     * The order in which `orderBy` is called matters and is the order it appears in the SQL.
     *
     * @column    The name of the column(s) to order by.
     *            An expression (`builder.raw()`) can be passed as well.
     *            An array can be passed with any combination of simple values,
     *            array, struct, or list for each entry in the array
     *
     *            An example with all possible value styles:
     *                column = [
     *                    "last_name",
     *                    [ "age", "desc" ],
     *                    { column = "favorite_color", direction = "desc" },
     *                    "height|desc"
     *                ];
     *            The column argument can also just accept a comman delimited list
     *            with a pipe ( | ) as the secondary delimiter denoting the direction
     *            of the order by. The pipe delimiter is also used when parsing the
     *            column argument when it is passed as an array and the entry in the
     *            array is a pipe delimited string.
     *
     * @direction The direction by which to order the query.  Accepts "asc" OR "desc". Default: "asc". If column argument is an array this argument will be used as the default value for all entries in the column list or array that fail to specify a direction for a speicifc column.
     *
     * @return    qb.models.Query.QueryBuilder
     */
    public QueryBuilder function orderBy( required any column, string direction = "asc" ) {
        getCollaborator( "QueryValidator" ).validateOrderDirection( arguments.direction );
        arguments.direction = lCase( trim( arguments.direction ) );
        // We are trying to determine if a positional array of [ column, direction ]
        // was passed in.  This is the craziness that does that.
        if (
            !isClosure( arguments.column ) &&
            !isCustomFunction( arguments.column ) &&
            !getUtils().isBuilder( arguments.column ) &&
            !getUtils().isExpression( arguments.column ) &&
            isArray( arguments.column ) &&
            arguments.column.len() == 2 &&
            isSimpleValue( arguments.column[ 1 ] ) &&
            isSimpleValue( arguments.column[ 2 ] ) &&
            ( arguments.column[ 2 ] == "asc" || arguments.column[ 2 ] == "desc" )
        ) {
            arguments.direction = arguments.column[ 2 ];
            arguments.column = arguments.column[ 1 ];
        }

        if ( isSimpleValue( arguments.column ) ) {
            arguments.column = splitColumnList( arguments.column );
        }

        var originalOrders = variables.orders.isEmpty() ? [] : arraySlice( variables.orders, 1 );
        var originalOrderBindings = variables.bindings.orderBy.isEmpty()
         ? []
         : arraySlice( variables.bindings.orderBy, 1 );
        var commonTableState = getCollaborator( "QueryExecutor" ).captureCommonTableState( this );
        try {
            for ( var col in arrayWrap( arguments.column ) ) {
                orderBySingle( col, arguments.direction );
            }
        } catch ( any e ) {
            variables.orders = originalOrders;
            variables.bindings.orderBy = originalOrderBindings;
            getCollaborator( "QueryExecutor" ).restoreCommonTableState( this, commonTableState );
            rethrow;
        }
        return this;
    }

    /**
     * Adds a single order by clause to the query.
     *
     * @column    The name of the column(s) to order by.
     * @direction The direction by which to order the query.  Accepts "asc" OR "desc". Default: "asc".
     *
     * @return qb.models.Query.QueryBuilder
     */
    private QueryBuilder function orderBySingle( required any column, string direction = "asc" ) {
        if (
            isClosure( arguments.column ) ||
            isCustomFunction( arguments.column ) ||
            getUtils().isBuilder( arguments.column )
        ) {
            return orderBySub( arguments.column, arguments.direction );
        }

        // check the value of the current iteration to determine what blend of column def they went with
        // ex: "DATE(created_at)" -- RAW expression
        if ( getUtils().isExpression( column ) ) {
            var expressionBindings = extractExpressionBindings( column );
            variables.orders.append( { direction: "raw", column: getUtils().copyInputValue( column ) } );
            addPreparedBindings( expressionBindings, "orderBy" );
            return this;
        }

        // ex: "age|desc" || "last_name"
        if ( isSimpleValue( column ) ) {
            if ( hasDelimitedIdentifier( arguments.column ) ) {
                var parser = variables.grammar.getIdentifierParser();
                var parts = parser.split( trim( arguments.column ), "|" );
                var parsed = parts.len() == 1
                 ? parser.parseAlias( parts[ 1 ] )
                 : { name: trim( parts[ 1 ] ), alias: trim( parts[ 2 ] ) };
                variables.orders.append( {
                    direction: arrayFindNoCase( variables.directions, parsed.alias ) ? parsed.alias : arguments.direction,
                    column: mapToColumnType( applyColumnFormatter( parsed.name ) )
                } );
                return this;
            }
            var delimiter = find( "|", column ) > 0 ? "|" : " ";
            var colName = listFirst( column, delimiter );
            // ex: "age|desc"
            if ( listLen( column, delimiter ) == 2 ) {
                var dir = ( arrayFindNoCase( variables.directions, listLast( column, delimiter ) ) ) ? listLast(
                    column,
                    delimiter
                ) : direction;
            } else {
                var dir = direction;
            }

            // now append the simple value column name and determined direction
            variables.orders.append( { direction: dir, column: mapToColumnType( applyColumnFormatter( colName ) ) } );
            return this;
        }

        // ex: { "column" = "favorite_color" } || { "column" = "favorite_color", direction = "desc" }
        if ( isStruct( column ) && structKeyExists( column, "column" ) ) {
            // as long as the struct provided contains the column keyName then we can append it. If the direction column is omitted we will assume direction argument's value
            if ( getUtils().isExpression( column.column ) ) {
                var expressionBindings = extractExpressionBindings( column.column );
                variables.orders.append( { direction: "raw", column: getUtils().copyInputValue( column.column ) } );
                addPreparedBindings( expressionBindings, "orderBy" );
            } else {
                var dir = (
                    structKeyExists( column, "direction" ) && arrayFindNoCase( variables.directions, column.direction )
                ) ? column.direction : direction;
                variables.orders.append( { direction: dir, column: mapToColumnType( applyColumnFormatter( column.column ) ) } );
            }
            return this;
        }

        // ex: [ "age", "desc" ]
        if ( isArray( column ) ) {
            // assume position 1 is the column name and position 2 if it exists and is a valid direction ( asc | desc ) use it.
            variables.orders.append( {
                direction: ( arrayLen( column ) == 2 && arrayFindNoCase( variables.directions, column[ 2 ] ) ) ? column[ 2 ] : direction,
                column: mapToColumnType( applyColumnFormatter( column[ 1 ] ) )
            } );
            return this;
        }

        variables.orders.append( { direction: direction, column: mapToColumnType( applyColumnFormatter( column ) ) } );
        return this;
    }

    /**
     * Add an order by clause to the query with the direction 'asc'.
     * To order by multiple columns, call `orderBy` multiple times.
     * The order in which `orderBy` is called matters and is the order it appears in the SQL.
     *
     * @column The name of the column(s) to order by.
     *         An expression (`builder.raw()`) can be passed as well.
     *         An array can be passed with any combination of simple values,
     *         array, struct, or list for each entry in the array
     *
     *         An example with all possible value styles:
     *             column = [
     *                 "last_name",
     *                 [ "age", "desc" ],
     *                 { column = "favorite_color", direction = "desc" },
     *                 "height|desc"
     *             ];
     *         The column argument can also just accept a comman delimited list
     *         with a pipe ( | ) as the secondary delimiter denoting the direction
     *         of the order by. The pipe delimiter is also used when parsing the
     *         column argument when it is passed as an array and the entry in the
     *         array is a pipe delimited string.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function orderByAsc( required any column ) {
        arguments.direction = "asc";
        return orderBy( argumentCollection = arguments );
    }

    /**
     * Add an order by clause to the query with the direction 'desc'.
     * To order by multiple columns, call `orderBy` multiple times.
     * The order in which `orderBy` is called matters and is the order it appears in the SQL.
     *
     * @column The name of the column(s) to order by.
     *         An expression (`builder.raw()`) can be passed as well.
     *         An array can be passed with any combination of simple values,
     *         array, struct, or list for each entry in the array
     *
     *         An example with all possible value styles:
     *             column = [
     *                 "last_name",
     *                 [ "age", "desc" ],
     *                 { column = "favorite_color", direction = "desc" },
     *                 "height|desc"
     *             ];
     *         The column argument can also just accept a comman delimited list
     *         with a pipe ( | ) as the secondary delimiter denoting the direction
     *         of the order by. The pipe delimiter is also used when parsing the
     *         column argument when it is passed as an array and the entry in the
     *         array is a pipe delimited string.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function orderByDesc( required any column ) {
        arguments.direction = "desc";
        return orderBy( argumentCollection = arguments );
    }

    /**
     * Adds a random order to the query.
     *
     * @sql    The sql to add directly to the orders.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function orderByRandom() {
        variables.orders.append( { direction: "random" } );
        return this;
    }

    /**
     * Adds a raw statement as an order by
     *
     * @sql    The sql to add directly to the orders.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function orderByRaw( required any sql, array bindings = [] ) {
        return orderBy( raw( arguments.sql, arguments.bindings ) );
    }

    /**
     * Add an order by clause with a subquery to the query.
     *
     * @query     The builder instance or closure to define the query.
     * @direction The direction by which to order the query.  Accepts "asc" OR "desc". Default: "asc".
     *
     * @return    qb.models.Query.QueryBuilder
     */
    public QueryBuilder function orderBySub( required any query, string direction = "asc" ) {
        getCollaborator( "QueryValidator" ).validateOrderDirection( arguments.direction );
        arguments.direction = lCase( trim( arguments.direction ) );
        if ( !getUtils().isBuilder( arguments.query ) ) {
            var callback = arguments.query;
            arguments.query = newQuery();
            callback( arguments.query );
        }

        arguments.query = getCollaborator( "QueryExecutor" ).snapshotBuilder( this, arguments.query );

        variables.orders.append( { direction: arguments.direction, query: arguments.query } );
        addPreparedBindings( arguments.query.getBindings(), "orderBy" );
        return this;
    }

    /**
     * Clears the currently configured orders for the query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function clearOrders() {
        variables.orders = [];
        clearBindings( only = [ "orderBy" ] );
        return this;
    }

    /**
     * Clears the currently configured orders for the query.
     * Then it adds the passed in orders to the query.
     *
     * @column    The name of the column(s) to order by.
     *            An expression (`builder.raw()`) can be passed as well.
     *            An array can be passed with any combination of simple values,
     *            array, struct, or list for each entry in the array
     *
     *            An example with all possible value styles:
     *                column = [
     *                    "last_name",
     *                    [ "age", "desc" ],
     *                    { column = "favorite_color", direction = "desc" },
     *                    "height|desc"
     *                ];
     *            The column argument can also just accept a comman delimited list
     *            with a pipe ( | ) as the secondary delimiter denoting the direction
     *            of the order by. The pipe delimiter is also used when parsing the
     *            column argument when it is passed as an array and the entry in the
     *            array is a pipe delimited string.
     * @direction The direction by which to order the query.  Accepts "asc" OR "desc". Default: "asc". If column argument is an array this argument will be used as the default value for all entries in the column list or array that fail to specify a direction for a speicifc column.
     *
     * @return    qb.models.Query.QueryBuilder
     */
    public QueryBuilder function reorder( required any column, string direction = "asc" ) {
        var originalOrders = variables.orders;
        var originalOrderBindings = variables.bindings.orderBy;
        try {
            clearOrders();
            return orderBy( argumentCollection = arguments );
        } catch ( any e ) {
            variables.orders = originalOrders;
            variables.bindings.orderBy = originalOrderBindings;
            rethrow;
        }
    }

    /*******************************************************************************\
    |         UNION functions                                                       |
    \*******************************************************************************/

    /**
     * Add a UNION statement to the SQL.
     *
     * @input   Either a QueryBuilder instance or a closure to define the derived query.
     * @all     Determines if UNION statement should be a "UNION ALL".  Passing this as an argument is discouraged.  Use the dedicated `unionAll` where possible.
     *
     * @return  qb.models.Query.QueryBuilder
     */
    public QueryBuilder function union( required any input, boolean all = false ) {
        // since we have a callback, we generate a new query object and pass it into the callback
        if ( isClosure( arguments.input ) || isCustomFunction( arguments.input ) ) {
            var subquery = newQuery();
            arguments.input( subquery );
            // replace the original query builder with the results of the sub-query
            arguments.input = subquery;
        }
        arguments.input = getCollaborator( "QueryExecutor" ).snapshotBuilder( this, arguments.input );

        // track the union statement
        variables.unions.append( { query: arguments.input, all: arguments.all } );

        // track the bindings for the CTE
        addPreparedBindings( arguments.input.getBindings(), "union" );

        return this;
    }

    /**
     * Add a UNION ALL statement to the SQL.
     *
     * @input Either a QueryBuilder instance or a closure to define the derived query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function unionAll( required any input ) {
        return union( arguments.input, true );
    }

    /*******************************************************************************\
    |         CTE functions                                                         |
    \*******************************************************************************/

    /**
     * Adds a new COMMON TABLE EXPRESSION (CTE) to the SQL.
     *
     * @name        The name of the CTE.
     * @input       Either a QueryBuilder instance or a closure to define the derived query.
     * @columns     An optional array containing the columns to include in the CTE.
     * @recursive   Determines if CTE statement should be a recursive CTE.  Passing this as an argument is discouraged.  Use the dedicated `withRecursive` where possible.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function with(
        required string name,
        required any input,
        array columns = [],
        boolean recursive = false
    ) {
        // since we have a callback, we generate a new query object and pass it into the callback
        if ( isClosure( arguments.input ) || isCustomFunction( arguments.input ) ) {
            var subquery = newQuery();
            arguments.input( subquery );
            // replace the original query builder with the results of the sub-query
            arguments.input = subquery;
        }
        arguments.input = getCollaborator( "QueryExecutor" ).snapshotBuilder( this, arguments.input );

        var cteColumns = [];
        for ( var column in arguments.columns ) {
            cteColumns.append( mapToColumnType( applyColumnFormatter( column ) ) );
        }

        // track the union statement
        arrayAppend(
            variables.commonTables,
            {
                name: mapToColumnType( arguments.name ),
                query: arguments.input,
                columns: cteColumns,
                recursive: arguments.recursive
            }
        );

        // track the bindings for the CTE
        addPreparedBindings( arguments.input.getBindings(), "commonTables" );

        return this;
    }

    /**
     * Adds a new recursive COMMON TABLE EXPRESSION (CTE) to the SQL.
     *
     * @alias       The name of the CTE.
     * @input       Either a QueryBuilder instance or a closure to define the derived query.
     * @columns     An optional array containing the columns to include in the CTE.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function withRecursive( required string name, required any input, array columns = [] ) {
        arguments.recursive = true;
        return with( argumentCollection = arguments );
    }

    /**
     * Sets the limit value for the query.
     *
     * @value The limit value for the query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function limit( required numeric value ) {
        variables.limitValue = arguments.value > 0 ? arguments.value : 0;
        return this;
    }

    /**
     * Sets the limit value for the query.
     * Alias for `limit`.
     *
     * @value The limit value for the query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function take( required numeric value ) {
        return limit( argumentCollection = arguments );
    }

    /**
     * Sets the offset value for the query.
     *
     * @value The offset value for the query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function offset( required numeric value ) {
        variables.offsetValue = arguments.value > 0 ? arguments.value : 0;
        return this;
    }

    /**
     * Helper method to calculate the limit and offset given a page number and count per page.
     *
     * @page The page number to retrieve
     * @maxRows The number of records per page.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function forPage( required numeric page, required numeric maxRows ) {
        if ( shouldMaxRowsOverrideToAll( arguments.maxRows ) ) {
            variables.limitValue = javacast( "null", "" );
            variables.offsetValue = javacast( "null", "" );
            return this;
        }

        arguments.page = arguments.page > 0 ? arguments.page : 1;
        arguments.maxRows = arguments.maxRows > 0 ? arguments.maxRows : 0;
        this.offset( arguments.page * arguments.maxRows - arguments.maxRows );
        this.limit( arguments.maxRows );
        return this;
    }

    /**
     * Executes the configured query for the given page and maxRows.
     * A pagination collector will be returned with the results.
     *
     * @page    The page of results to return.
     * @maxRows The number of rows to return.
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @return  PaginationCollector
     */
    public any function paginate( numeric page = 1, numeric maxRows = 25, struct options = {} ) {
        arguments.page = arguments.page > 0 ? arguments.page : 1;
        var totalRecords = getCountForPagination( options = options );
        var results = forPage( page, maxRows ).get( options = options );
        return getPaginationCollector().generateWithResults(
            totalRecords = totalRecords,
            results = results,
            page = arguments.page,
            maxRows = arguments.maxRows
        );
    }

    /**
     * Executes the configured query for the given page and maxRows.
     * A pagination collector will be returned with the simple paginated results.
     * This method avoids calling `count` for times when the count is unneeded or performance-intensive.
     *
     * @page    The page of results to return.
     * @maxRows The number of rows to return.
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @return  PaginationCollector
     */
    public any function simplePaginate( numeric page = 1, numeric maxRows = 25, struct options = {} ) {
        arguments.page = arguments.page > 0 ? arguments.page : 1;
        var shouldReturnAllRows = shouldMaxRowsOverrideToAll( arguments.maxRows );
        var paginationQuery = forPage( arguments.page, arguments.maxRows );
        if ( !shouldReturnAllRows ) {
            paginationQuery.limit( arguments.maxRows + 1 );
        }
        var results = paginationQuery.get( options = arguments.options );
        var collectedResults = getPaginationCollector().generateSimpleWithResults(
            results = results,
            page = arguments.page,
            maxRows = shouldReturnAllRows ? max( 1, results.len() ) : arguments.maxRows
        );
        if (
            shouldReturnAllRows &&
            isStruct( collectedResults ) &&
            collectedResults.keyExists( "pagination" ) &&
            isStruct( collectedResults.pagination )
        ) {
            collectedResults.pagination.maxRows = 0;
            collectedResults.pagination.offset = 0;
            collectedResults.pagination.hasMore = false;
        }
        return collectedResults;
    }

    /**
     * Gets the count for the pagination query.
     * The execution method changes based on different query configurations.
     *
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @return  numeric
     */
    private numeric function getCountForPagination( struct options = {} ) {
        if ( !variables.groups.isEmpty() || !variables.havings.isEmpty() || variables.distinct ) {
            var executor = getCollaborator( "QueryExecutor" );
            var countSource = executor.cloneBuilder( builder = this, includeOrders = false );
            var countQuery = executor.prepareInternalExecutionBuilder( this, newQuery() );
            return executor
                .attachDerivedTableSnapshot( countQuery, countSource, "aggregate_table" )
                .count( options = arguments.options );
        }
        return count( options = arguments.options );
    }

    /*******************************************************************************\
    |                             control flow functions                            |
    \*******************************************************************************/

    /**
     * When is a useful helper method that introduces if / else control flow without breaking chainability.
     * When the `condition` is true, the `onTrue` callback is triggered.  If the `condition` is false and an `onFalse` callback is passed, it is triggered.  Otherwise, the query is returned unmodified.
     *
     * @condition       A boolean condition that if true will trigger the `onTrue` callback. If not true, the `onFalse` callback will trigger if it was passed. Otherwise, the query is returned unmodified.
     * @onTrue          A closure that will be triggered if the `condition` is true.
     * @onFalse         A closure that will be triggered if the `condition` is false.
     * @withoutScoping  Flag to turn off the automatic scoping of where clauses during the callback.
     *
     * @return          qb.models.Query.QueryBuilder
     */
    public QueryBuilder function when(
        required boolean condition,
        required function onTrue,
        function onFalse,
        boolean withoutScoping = false
    ) {
        if ( arguments.withoutScoping ) {
            if ( arguments.condition ) {
                arguments.onTrue( this );
            } else if ( !isNull( arguments.onFalse ) ) {
                arguments.onFalse( this );
            }
        } else {
            var originalWhereCount = getWheres().len();
            if ( arguments.condition ) {
                arguments.onTrue( this );
            } else if ( !isNull( arguments.onFalse ) ) {
                arguments.onFalse( this );
            }
            getPredicateClause().scopeNewWheres( this, originalWhereCount );
        }

        return this;
    }

    /**
     * Runs a callback then checks if any where clauses should be scoped
     *
     * @callback  The callback to run and then check if where clauses need to be scoped.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function withScoping( required function callback ) {
        arguments.builder = this;
        return getPredicateClause().withScoping( argumentCollection = arguments );
    }

    /**
     * Tap takes a callback and calls that callback with a copy of the current query.
     * The results of calling the callback are ignored.  The query is returned unmodified.
     *
     * @callback A callback to execute with the current query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function tap( required callback ) {
        callback( clone( this ) );
        return this;
    }

    /*******************************************************************************\
    |                        INSERT / UPDATE / DELETE functions                     |
    \*******************************************************************************/

    /**
     * Inserts a single struct or an array of structs in to a table.
     * This call must come after setting the query's table using `from` or `table`.
     *
     * @values A struct or array of structs to insert in to the table.
     * @options Any options to pass to `queryExecute`. Default: {}.
     * @toSql If true, returns the raw sql string instead of running the query.  Useful for debugging. Default: false.
     *
     * @return query
     */
    public any function insert( required any values, struct options = {}, boolean toSql = false ) {
        if ( arguments.values.isEmpty() ) {
            return;
        }

        if ( !isArray( arguments.values ) ) {
            if ( !isStruct( arguments.values ) ) {
                throw(
                    type = "InvalidSQLType",
                    message = "Please pass a struct or an array of structs mapping columns to values"
                );
            }
            arguments.values = [ arguments.values ];
        }

        var columns = buildColumnDefinitions( getGrammar().resolveInsertColumnNames( arguments.values ), true );
        var bindingData = buildInsertBindingData( arguments.values, columns );
        var newBindings = bindingData.rows;
        var newInsertBindings = bindingData.flattened;

        typeColumnDefinitions( columns );

        var sql = withGrammarWrapping( "compileInsert", { "query": this, "columns": columns, "values": newBindings } );

        variables.bindings.insert = newInsertBindings;
        clearBindings( except = "insert" );

        if ( toSql ) {
            return sql;
        }

        return runQuery( sql, arguments.options, "result" );
    }

    /**
     * Inserts a large set of rows using a grammar's native bulk strategy when available,
     * falling back to parameter-aware batches otherwise.
     *
     * @values An array of structs to insert in to the table.
     * @sqlTypes SQL types keyed by column name. Types are inferred for columns not provided.
     * @chunkSize The preferred number of rows per batch. A non-positive value uses all rows, subject to grammar parameter limits. Default: 0.
     * @options Any options to pass to `queryExecute`. Default: {}.
     * @toSql If true, returns the raw SQL strings instead of running the queries. Useful for debugging. Default: false.
     *
     * @return array
     */
    public array function insertBulk(
        required array values,
        struct sqlTypes = {},
        numeric chunkSize = 0,
        struct options = {},
        boolean toSql = false
    ) {
        if ( arguments.values.isEmpty() ) {
            return [];
        }

        var columnCount = getGrammar().resolveInsertColumnNames( arguments.values ).len();
        if ( columnCount == 0 ) {
            throw( type = "InvalidSQLType", message = "Please pass structs with at least one column to insertBulk." );
        }

        var originalBindings = {};
        for ( var bindingType in variables.bindings ) {
            originalBindings[ bindingType ] = variables.bindings[ bindingType ].isEmpty()
             ? []
             : arraySlice( variables.bindings[ bindingType ], 1 );
        }

        try {
            clearBindings();

            var safeChunkSize = arguments.values.len();
            if ( !getGrammar().supportsBulkInsert() && getGrammar().parameterLimit > 0 ) {
                safeChunkSize = max( 1, floor( getGrammar().parameterLimit / columnCount ) );
            }
            if ( arguments.chunkSize > 0 ) {
                safeChunkSize = min( safeChunkSize, arguments.chunkSize );
            }

            var results = [];
            for ( var offset = 1; offset <= arguments.values.len(); offset += safeChunkSize ) {
                var batchSize = min( safeChunkSize, arguments.values.len() - offset + 1 );
                var batch = arguments.values.slice( offset, batchSize );

                if ( getGrammar().supportsBulkInsert() ) {
                    var bulkInsert = getGrammar().prepareBulkInsert( this, batch, arguments.sqlTypes );
                    addPreparedBindings( [ bulkInsert.binding ], "insert" );
                    var sql = withGrammarWrapping(
                        "compileBulkInsert",
                        { "query": this, "columns": bulkInsert.columns }
                    );
                    if ( arguments.toSql ) {
                        results.append( sql );
                    } else {
                        results.append( runQuery( sql, arguments.options, "result" ) );
                        clearBindings( only = [ "insert" ] );
                    }
                } else {
                    var executor = getQueryExecutor();
                    var batchQuery = executor.prepareInternalExecutionBuilder( this, executor.cloneBuilder( this ) );
                    results.append(
                        batchQuery.insert( values = batch, options = arguments.options, toSql = arguments.toSql )
                    );
                }
            }

            return results;
        } catch ( any e ) {
            variables.bindings = originalBindings;
            rethrow;
        }
    }

    /**
     * Inserts data into a table based off of a query.
     * This call must come after setting the query's table using `from` or `table`.
     *
     * @source A callback function or QueryBuilder object to insert records from.
     * @columns An array of columns to insert. If no columns are passed, the columns will be derived from the source columns and aliases.
     * @options Any options to pass to `queryExecute`. Default: {}.
     * @toSql If true, returns the raw sql string instead of running the query.  Useful for debugging. Default: false.
     *
     * @return query
     */
    public any function insertUsing(
        required any source,
        array columns,
        struct options = {},
        boolean toSql = false
    ) {
        var originalBindings = {};
        for ( var bindingType in variables.bindings ) {
            originalBindings[ bindingType ] = variables.bindings[ bindingType ].isEmpty()
             ? []
             : arraySlice( variables.bindings[ bindingType ], 1 );
        }
        var executor = getCollaborator( "QueryExecutor" );
        var commonTableState = executor.captureCommonTableState( this );

        try {
            if ( isClosure( arguments.source ) || isCustomFunction( arguments.source ) ) {
                var callback = arguments.source;
                arguments.source = newQuery();
                callback( arguments.source );
            }
            arguments.source = executor.snapshotBuilder( this, arguments.source );

            clearBindings( except = [ "commonTables" ] );

            if ( isNull( arguments.columns ) ) {
                arguments.columns = [];
                for ( var column in arguments.source.getColumns() ) {
                    arguments.columns.append( getGrammar().extractAlias( mapToColumnType( column ) ) );
                }
                if ( arguments.columns.len() == 1 && arguments.columns[ 1 ] == "*" ) {
                    arguments.columns = [];
                }
            }

            var formattedColumns = buildColumnDefinitions( arguments.columns );

            addBindingsFromBuilder( arguments.source );

            typeColumnDefinitions( formattedColumns );

            var sql = withGrammarWrapping(
                "compileInsertUsing",
                { "query": this, "columns": formattedColumns, "source": arguments.source }
            );
        } catch ( any e ) {
            executor.restoreCommonTableState( this, commonTableState );
            variables.bindings = originalBindings;
            rethrow;
        }

        if ( toSql ) {
            return sql;
        }

        return runQuery( sql, arguments.options, "result" );
    }

    /**
     * Inserts data into a table ignoring any duplicate keys when inserting.
     * This call must come after setting the query's table using `from` or `table`.
     *
     * @values A struct or array of structs to insert in to the table.
     * @target An array of key column names to match on (for SQL Server and Oracle grammars)
     * @options Any options to pass to `queryExecute`. Default: {}.
     * @toSql If true, returns the raw sql string instead of running the query.  Useful for debugging. Default: false.
     *
     * @return query
     */
    public any function insertIgnore(
        required any values,
        array target = [],
        struct options = {},
        boolean toSql = false
    ) {
        if ( values.isEmpty() ) {
            return;
        }

        if ( !isArray( values ) ) {
            if ( !isStruct( values ) ) {
                throw(
                    type = "InvalidSQLType",
                    message = "Please pass a struct or an array of structs mapping columns to values"
                );
            }
            values = [ values ];
        }

        var columns = buildColumnDefinitions( getGrammar().resolveInsertColumnNames( arguments.values ), true );
        var bindingData = buildInsertBindingData( arguments.values, columns );
        var newBindings = bindingData.rows;
        var newInsertBindings = bindingData.flattened;

        arguments.target = buildColumnDefinitions( arrayWrap( arguments.target ) );

        typeColumnDefinitions( columns );
        typeColumnDefinitions( arguments.target );

        var sql = withGrammarWrapping(
            "compileInsertIgnore",
            {
                "qb": this,
                "columns": columns,
                "target": arguments.target,
                "values": newBindings
            }
        );

        variables.bindings.insert = newInsertBindings;
        clearBindings( except = "insert" );

        if ( toSql ) {
            return sql;
        }

        return runQuery( sql, arguments.options, "result" );
    }

    public QueryBuilder function returning( required any columns ) {
        var returningColumns = isArray( arguments.columns ) ? arguments.columns : splitColumnList( arguments.columns );
        var formattedReturningColumns = [];
        for ( var column in returningColumns ) {
            formattedReturningColumns.append( mapToColumnType( unqualifyColumn( applyColumnFormatter( column ) ) ) );
        }
        variables.returning = formattedReturningColumns;
        return this;
    }

    public QueryBuilder function returningRaw( required any columns ) {
        var returningColumns = isArray( arguments.columns ) ? arguments.columns : [ arguments.columns ];
        var rawReturningColumns = [];
        for ( var column in returningColumns ) {
            rawReturningColumns.append( mapToColumnType( new Expression( column ) ) );
        }
        variables.returning = rawReturningColumns;
        return this;
    }

    public QueryBuilder function returningAll() {
        variables.returning = [ { "type": "simple", "value": "*" } ];
        return this;
    }

    /**
     * Updates a table with a struct of column and value pairs.
     * This call must come after setting the query's table using `from` or `table`.
     * Any constraining of the update query should be done using the appropriate WHERE statement before calling `update`.
     *
     * @values A struct of column and value pairs to update.
     * @options Any options to pass to `queryExecute`. Default: {}.
     * @toSql If true, returns the raw sql string instead of running the query.  Useful for debugging. Default: false.
     *
     * @return query
     */
    public any function update( struct values = {}, struct options = {}, boolean toSql = false ) {
        if ( !variables.updates.isEmpty() && usesNativeIdentifiers() ) {
            var updateKeys = variables.grammar.resolveInsertColumnNames( [ arguments.values, variables.updates ] );
        } else {
            var updateKeys = arguments.values.keyArray();
            for ( var configuredUpdateKey in variables.updates ) {
                if ( !arguments.values.keyExists( configuredUpdateKey ) ) {
                    updateKeys.append( configuredUpdateKey );
                }
            }
        }
        var updateArray = buildColumnDefinitions( updateKeys, true );

        var resolvedUpdateValues = {};
        var newUpdateBindings = [];
        var executor = getCollaborator( "QueryExecutor" );
        var commonTableState = executor.captureCommonTableState( this );
        var sql = "";
        try {
            for ( var column in updateArray ) {
                var value = arguments.values.keyExists( column.original )
                 ? arguments.values[ column.original ]
                 : variables.updates[ column.original ];
                if ( isCustomFunction( value ) || isClosure( value ) ) {
                    var subselect = newQuery();
                    value( subselect );
                    resolvedUpdateValues[ column.original ] = executor.snapshotBuilder( this, subselect );
                    newUpdateBindings.append( resolvedUpdateValues[ column.original ].getBindings(), true );
                } else if ( getUtils().isBuilder( value ) ) {
                    resolvedUpdateValues[ column.original ] = executor.snapshotBuilder( this, value );
                    newUpdateBindings.append( resolvedUpdateValues[ column.original ].getBindings(), true );
                } else if ( getUtils().isExpression( value ) ) {
                    resolvedUpdateValues[ column.original ] = value;
                    newUpdateBindings.append( extractExpressionBindings( value ), true );
                } else {
                    resolvedUpdateValues[ column.original ] = value;
                    newUpdateBindings.append( getUtils().extractBinding( value, variables.grammar ) );
                }
            }

            typeColumnDefinitions( updateArray );

            sql = withGrammarWrapping(
                "compileUpdate",
                { "query": this, "columns": updateArray, "updateMap": resolvedUpdateValues }
            );
        } catch ( any e ) {
            executor.restoreCommonTableState( this, commonTableState );
            rethrow;
        }

        variables.bindings.update = newUpdateBindings;

        if ( toSql ) {
            return sql;
        }

        return runQuery(
            sql,
            arguments.options,
            "result",
            getBindings( order = getGrammar().getUpdateBindingOrder( this ) )
        );
    }

    /**
     * Adds values to later update
     *
     * @values A struct of values to update
     *
     * @return qb.models.Query.QueryBuilder
     */
    function addUpdate( required struct values ) {
        if ( usesNativeIdentifiers() ) {
            // Check conflicting spellings before the case-insensitive struct merges them.
            variables.grammar.resolveInsertColumnNames( [ variables.updates, arguments.values ] );
        }
        structAppend( variables.updates, arguments.values, true );
        return this;
    }

    /**
     * If the query returns any rows, updates the first result found. Otherwise, inserts the values into the table.
     * This call must come after setting the query's table using `from` or `table`.
     * Any constraining of the query should be done using the appropriate WHERE statement before calling `updateOrInsert`.
     *
     * @values A struct of column and value pairs to update.
     * @options Any options to pass to `queryExecute`. Default: {}.
     * @toSql If true, returns the raw sql string instead of running the query.  Useful for debugging. Default: false.
     *
     * @return query
     */
    public any function updateOrInsert( required struct values, struct options = {}, boolean toSql = false ) {
        if ( exists( options = arguments.options ) ) {
            return this.limit( 1 ).update( argumentCollection = arguments );
        }

        return this.insert( argumentCollection = arguments );
    }


    /**
     * Inserts rows that do not exist and updates rows matching the target columns.
     *
     * @values The values to insert or the columns selected by the source query.
     * @target The columns used to determine whether a row already exists.
     * @update The columns or explicit values to update when a row matches.
     * @source An optional query builder or callback used as the source rows.
     * @deleteUnmatched Whether to delete target rows missing from the source, or a callback constraining those deletes.
     * @options Options passed to `queryExecute`.
     * @toSql Whether to return SQL instead of executing the query.
     * @matchNulls Whether two NULL target values should be considered a match. Supported by MERGE grammars.
     *
     * @return The query result, compiled SQL, or nothing when no values are provided.
     */
    public any function upsert(
        required any values,
        required any target,
        any update,
        any source,
        any deleteUnmatched = false,
        struct options = {},
        boolean toSql = false,
        boolean matchNulls = false
    ) {
        if ( arguments.values.isEmpty() ) {
            return;
        }

        var originalBindings = {};
        for ( var bindingType in variables.bindings ) {
            originalBindings[ bindingType ] = variables.bindings[ bindingType ].isEmpty()
             ? []
             : arraySlice( variables.bindings[ bindingType ], 1 );
        }
        var executor = getCollaborator( "QueryExecutor" );
        var commonTableState = executor.captureCommonTableState( this );

        try {
            clearBindings( except = [ "commonTables" ] );

            if ( !isNull( arguments.source ) && ( isClosure( arguments.source ) || isCustomFunction( arguments.source ) ) ) {
                var callback = arguments.source;
                arguments.source = newQuery();
                callback( arguments.source );
            }

            if ( !isNull( arguments.source ) ) {
                arguments.source = getCollaborator( "QueryExecutor" ).snapshotBuilder( this, arguments.source );
                addPreparedBindings( arguments.source.getBindings(), "insert" );
            }

            if ( !isArray( arguments.values ) ) {
                if ( !isStruct( arguments.values ) ) {
                    throw(
                        type = "InvalidSQLType",
                        message = "Please pass a struct or an array of structs mapping columns to values"
                    );
                }
                arguments.values = arrayWrap( arguments.values );
            }

            if ( !isNull( arguments.update ) && arguments.update.isEmpty() ) {
                if ( !isNull( arguments.source ) ) {
                    return this.insertUsing(
                        columns = arguments.values,
                        source = arguments.source,
                        options = arguments.options,
                        toSql = arguments.toSql
                    );
                }
                return this.insert( values = arguments.values, options = arguments.options, toSql = arguments.toSql );
            }

            arguments.target = buildColumnDefinitions( arrayWrap( arguments.target ) );

            var columns = [];
            if ( isStruct( arguments.values[ 1 ] ) ) {
                columns = getGrammar().resolveInsertColumnNames( arguments.values );
            } else {
                columns = arguments.values;
            }
            columns = buildColumnDefinitions( columns );
            if ( isStruct( arguments.values[ 1 ] ) ) {
                columns = sortColumnDefinitions( columns );
            }

            var updateArray = [];
            if ( isNull( arguments.update ) ) {
                arguments.update = columns;
            } else {
                if ( isArray( arguments.update ) ) {
                    arguments.update = buildColumnDefinitions( arguments.update );
                }
            }

            if ( isArray( arguments.update ) ) {
                updateArray = arguments.update;
            } else {
                updateArray = buildColumnDefinitions( arguments.update.keyArray() );
            }

            updateArray = sortColumnDefinitions( updateArray );

            var newInsertBindings = [];
            if ( isStruct( arguments.values[ 1 ] ) ) {
                var bindingData = buildInsertBindingData( arguments.values, columns );
                newInsertBindings = bindingData.rows;
                addPreparedBindings( bindingData.flattened, "insert" );
            }

            if ( isStruct( arguments.update ) ) {
                for ( var column in updateArray ) {
                    if (
                        isNull( arguments.update[ column.original ] ) ||
                        getUtils().isNotExpression( arguments.update[ column.original ] )
                    ) {
                        addPreparedBindings(
                            getUtils().extractBinding(
                                isNull( arguments.update[ column.original ] )
                                 ? javacast( "null", "" )
                                 : arguments.update[ column.original ],
                                variables.grammar
                            ),
                            "insert"
                        );
                    } else {
                        addExpressionBindings( arguments.update[ column.original ], "insert" );
                    }
                }
            }

            if ( isClosure( arguments.deleteUnmatched ) || isCustomFunction( arguments.deleteUnmatched ) ) {
                var deleteRestrictions = newQuery().setColumnFormatter( qualifyUpsertTargetColumn );
                arguments.deleteUnmatched( deleteRestrictions );
                arguments.deleteUnmatched = deleteRestrictions;
            }

            if ( getUtils().isBuilder( arguments.deleteUnmatched ) ) {
                arguments.deleteUnmatched = getCollaborator( "QueryExecutor" ).snapshotBuilder(
                    this,
                    arguments.deleteUnmatched
                );
                addPreparedBindings( arguments.deleteUnmatched.getBindings(), "insert" );
            }

            typeColumnDefinitions( columns );
            typeColumnDefinitions( updateArray );
            typeColumnDefinitions( arguments.target );

            var sql = withGrammarWrapping(
                "compileUpsert",
                {
                    "qb": this,
                    "insertColumns": columns,
                    "values": newInsertBindings,
                    "updateColumns": updateArray,
                    "updates": arguments.update,
                    "target": arguments.target,
                    "source": isNull( arguments.source ) ? javacast( "null", "" ) : arguments.source,
                    "deleteUnmatched": arguments.deleteUnmatched,
                    "matchNulls": arguments.matchNulls
                }
            );
        } catch ( any e ) {
            executor.restoreCommonTableState( this, commonTableState );
            variables.bindings = originalBindings;
            rethrow;
        }

        if ( toSql ) {
            return sql;
        }

        return runQuery( sql, arguments.options, "result" );
    }


    /**
     * Deletes a record set.
     * This call must come after setting the query's table using `from` or `table`.
     * Any constraining of the update query should be done using the appropriate WHERE statement before calling `update`.
     *
     * @id A convenience argument for `where( "id", "=", arguments.id ).  The query can be constrained by normal WHERE methods if you have more complex needs.
     * @idColumnName The name of the id column for the delete shorthand. Default: "id".
     * @options Any options to pass to `queryExecute`. Default: {}.
     * @toSql If true, returns the raw sql string instead of running the query.  Useful for debugging. Default: false.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public any function delete(
        any id,
        string idColumnName = "id",
        struct options = {},
        boolean toSql = false
    ) {
        if ( !isNull( arguments.id ) ) {
            where( arguments.idColumnName, "=", arguments.id );
        }

        var sql = withGrammarWrapping( "compileDelete", { "query": this } );

        if ( toSql ) {
            return sql;
        }

        return runQuery( sql, arguments.options, "result" );
    }

    /*******************************************************************************\
    |                               binding functions                               |
    \*******************************************************************************/

    /**
     * Returns a flat array of bindings.  Used as the parameter list for `queryExecute`.
     *
     * @excpet An array of binding types to ignore
     *
     * @return array of bindings
     */
    public array function getBindings( array except = [], array order = [] ) {
        if ( arguments.order.isEmpty() ) {
            arguments.order = getGrammar().getSelectBindingOrder( this );
        }

        var flatBindings = [];
        for ( var type in arguments.order ) {
            if (
                !arrayContainsNoCase( arguments.except, type ) &&
                structKeyExists( variables.bindings, type )
            ) {
                flatBindings.append( variables.bindings[ type ], true );
            }
        }

        return flatBindings;
    }

    /**
     * Returns all the binding types and their associated bindings.
     *
     * @return struct of binding types and their bindings
     */
    public struct function getRawBindings() {
        return bindings;
    }

    /**
     * Clear all the bindings on the query.
     *
     * @return qb.models.Query.QueryBuilder
     */
    private QueryBuilder function clearBindings( only = [], except = [] ) {
        arguments.only = isArray( arguments.only ) ? arguments.only : [ arguments.only ];
        arguments.except = isArray( arguments.except ) ? arguments.except : [ arguments.except ];
        if ( arguments.only.isEmpty() ) {
            arguments.only = variables.bindings.keyArray();
        }

        for ( var bindingType in arguments.only ) {
            if ( !arrayContains( arguments.except, bindingType ) ) {
                variables.bindings[ bindingType ] = [];
            }
        }

        return this;
    }

    /**
     * Adds a single binding or an array of bindings to a query for a given type.
     *
     * @newBindings A single binding or an array of bindings to add for a given type.
     * @type The type of binding to add.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function addBindings( required any newBindings, string type = "where" ) {
        return addPreparedBindings( getUtils().copyInputValue( arguments.newBindings ), arguments.type );
    }

    /**
     * Internal. Append already extracted bindings without copying their values a second time.
     */
    public QueryBuilder function addPreparedBindings( required any newBindings, string type = "where" ) {
        if ( isArray( arguments.newBindings ) ) {
            variables.bindings[ arguments.type ].append( arguments.newBindings, true );
        } else {
            variables.bindings[ arguments.type ].append( arguments.newBindings );
        }

        return this;
    }

    /**
     * Normalizes the bindings carried by an Expression for query execution.
     */
    public array function extractExpressionBindings( required any expression ) {
        var expressionBindings = arguments.expression.getBindings();
        var extractedBindings = [];
        if ( !expressionBindings.isEmpty() ) {
            arrayResize( extractedBindings, expressionBindings.len() );
        }
        for ( var bindingIndex = 1; bindingIndex <= expressionBindings.len(); bindingIndex++ ) {
            extractedBindings[ bindingIndex ] = !arrayIsDefined( expressionBindings, bindingIndex ) || isNull(
                expressionBindings[ bindingIndex ]
            ) ? utils.extractBinding( grammar = variables.grammar ) : utils.extractBinding(
                expressionBindings[ bindingIndex ],
                variables.grammar
            );
        }
        return extractedBindings;
    }

    /**
     * Adds normalized bindings carried by an Expression to a binding group.
     */
    public QueryBuilder function addExpressionBindings( required any expression, required string type ) {
        addPreparedBindings( extractExpressionBindings( arguments.expression ), arguments.type );
        return this;
    }

    /**
     * Adds all of the bindings from another builder instance.
     *
     * @qb Another builder instance to copy all of the bindings from.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function addBindingsFromBuilder( required QueryBuilder qb ) {
        var bindingsByType = arguments.qb.getRawBindings();
        for ( var type in bindingsByType ) {
            var bindings = bindingsByType[ type ];
            addPreparedBindings( bindings, type );
        }

        return this;
    }

    /**
     * Merges bindings from a derived/sub-query
     *
     * @query The query to merge the bindings.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function mergeBindings( required QueryBuilder input ) {
        var bindings = input.getRawBindings();

        for ( var type in variables.bindings ) {
            variables.bindings[ type ].append( bindings[ type ], true );
        }

        return this;
    }

    /*******************************************************************************\
    |                              aggregate functions                              |
    \*******************************************************************************/

    /**
     * Return a count from a query.
     * The original query is unaltered by this operation.
     *
     * @column The column on which to count records. Default: "*".
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @return numeric
     */
    public any function count(
        string column = "*",
        any defaultValue = 0,
        struct options = {},
        boolean toSQL = false,
        any showBindings = false
    ) {
        arguments.type = "count";
        return aggregateQuery( argumentCollection = arguments );
    }

    public void function expectToHaveCount(
        required numeric expectedCount,
        any message,
        any detail,
        struct options = {},
        string column = "*",
        any defaultValue = 0
    ) {
        var queryCount = this.count(
            column = arguments.column,
            defaultValue = arguments.defaultValue,
            options = arguments.options
        );

        if ( queryCount != arguments.expectedCount ) {
            param arguments.message = "Expected #arguments.expectedCount# #arguments.expectedCount == 1 ? "record" : "records"# but received #queryCount#.";
            param arguments.detail = "Executed SQL statement: #this.count(
                column = arguments.column,
                defaultValue = arguments.defaultValue,
                options = arguments.options,
                toSQL = true,
                showBindings = "inline"
            )#";

            throw( type = "TestBox.AssertionFailed", message = arguments.message, detail = arguments.detail );
        }
    }

    public void function expectNotToHaveCount(
        required numeric expectedCount,
        any message,
        any detail,
        struct options = {},
        string column = "*",
        any defaultValue = 0
    ) {
        var queryCount = this.count(
            column = arguments.column,
            defaultValue = arguments.defaultValue,
            options = arguments.options
        );

        if ( queryCount == arguments.expectedCount ) {
            param arguments.message = "Expected not to find #arguments.expectedCount# #arguments.expectedCount == 1 ? "record" : "records"# but did.";
            param arguments.detail = "Executed SQL statement: #this.count(
                column = arguments.column,
                defaultValue = arguments.defaultValue,
                options = arguments.options,
                toSQL = true,
                showBindings = "inline"
            )#";

            throw( type = "TestBox.AssertionFailed", message = arguments.message, detail = arguments.detail );
        }
    }

    /**
     * Return the max of a column from a query.
     * The original query is unaltered by this operation.
     *
     * @column The column on which to find the max.
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @return any
     */
    public any function max( required string column, any defaultValue, struct options = {} ) {
        arguments.type = "max";
        return aggregateQuery( argumentCollection = arguments );
    }

    /**
     * Return the min of a column from a query.
     * The original query is unaltered by this operation.
     *
     * @column The column on which to find the min.
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @return any
     */
    public any function min( required string column, any defaultValue, struct options = {} ) {
        arguments.type = "min";
        return aggregateQuery( argumentCollection = arguments );
    }

    /**
     * Return the sum of a column from a query.
     * The original query is unaltered by this operation.
     *
     * @column The column on which to find the sum.
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @return any
     */
    public numeric function sum( required any column, any defaultValue = 0, struct options = {} ) {
        arguments.type = "sum";
        return aggregateQuery( argumentCollection = arguments );
    }

    /**
     * Return the sum of an Expression from a query.
     * The original query is unaltered by this operation.
     *
     * @expression The expression to use to calculate the sum.
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @return any
     */
    public numeric function sumRaw( required string expression, struct options = {} ) {
        arguments.column = raw( arguments.expression );
        return sum( argumentCollection = arguments );
    }

    /**
     * Perform an aggregate function on a query.
     * The original query is unaltered by this operation.
     *
     * @type The aggregate type to execute.
     * @column The column on which to find the specified aggregate. Default: "*".
     * @options Any options to pass to `queryExecute`. Default: {}.
     * @defaultValue An optional default value to use if the result is empty.
     *
     * @return any
     */
    private any function aggregateQuery(
        required string type,
        required any column = "*",
        struct options = {},
        any defaultValue,
        boolean toSQL = false,
        any showBindings = false
    ) {
        var aggregate = {
            type: arguments.type,
            column: mapToColumnType( applyColumnFormatter( arguments.column ) ),
            defaultValue: isNull( arguments.defaultValue ) ? javacast( "null", "" ) : arguments.defaultValue
        };
        var originalAggregate = getAggregate();
        var originalOrders = getOrders();
        var originalAggregateBindings = getRawBindings().aggregate;
        var originalColumns = [ { "type": "simple", "value": "*" } ];
        var shouldRestoreColumns = getUnions().isEmpty();
        try {
            setAggregate( aggregate );
            setOrders( [] );
            getRawBindings().aggregate = [];
            addColumnBindings( [ aggregate.column ], "aggregate" );
            if ( shouldRestoreColumns ) {
                originalColumns = getColumns();
                select( arguments.column );
            }

            if ( arguments.toSQL ) {
                return this.toSQL( showBindings = arguments.showBindings );
            }

            var result = getUsingReturnFormat( returnFormat = "query", options = arguments.options );
            if ( result.recordCount <= 0 && !isNull( arguments.defaultValue ) ) {
                return arguments.defaultValue;
            }
            return result.aggregate;
        } finally {
            if ( shouldRestoreColumns ) {
                select( originalColumns );
            }
            setAggregate( originalAggregate );
            setOrders( originalOrders );
            getRawBindings().aggregate = originalAggregateBindings;
        }
    }

    /**
     * Returns true if the query returns any rows.
     *
     * @options     Any options to pass to `queryExecute`. Default: {}.
     *
     * @return      boolean
     */
    public any function exists( struct options = {}, boolean toSQL = false ) {
        var executor = getQueryExecutor();
        var existsSource = executor.cloneBuilder( this ).setLimitValue( 1 );
        var existsQuery = executor.prepareInternalExecutionBuilder( this, newQuery() ).clearFrom();
        executor.hoistNestedCommonTables( existsSource, existsQuery );
        var existsSql = withGrammarWrapping( "compileSelect", { "query": existsSource } );
        existsQuery.selectRaw(
            "CASE WHEN EXISTS (#existsSql#) THEN 1 ELSE 0 END AS aggregate",
            existsSource.getBindings()
        );
        if ( arguments.toSQL ) {
            return existsQuery.toSQL();
        }

        var result = existsQuery.setReturnFormat( "query" ).get( options = arguments.options );
        return result.recordCount > 0 && result.aggregate == 1;
    }

    /**
     * Returns true if any records exist with the configured query.
     * If no records exist, it throws an RecordNotFound exception.
     *
     * @options       Any options to pass to `queryExecute`. Default: {}.
     * @errorMessage  An optional string error message.
     *
     * @throws        RecordNotFound
     *
     * @return        Boolean
     */
    public boolean function existsOrFail( struct options = {}, any errorMessage ) {
        if ( !this.exists( arguments.options ) ) {
            param arguments.errorMessage = "No rows found with constraints [#variables.utils.serializeBindings( this.getBindings(), variables.grammar )#]";
            throw( type = "RecordNotFound", message = arguments.errorMessage );
        }
        return true;
    }

    public void function expectToExist( any message, any detail, struct options = {} ) {
        if ( !this.exists( arguments.options ) ) {
            param arguments.message = "No rows found with constraints [#variables.utils.serializeBindings( this.getBindings(), variables.grammar )#]";
            param arguments.detail = "";

            throw( type = "TestBox.AssertionFailed", message = arguments.message, detail = arguments.detail );
        }
    }

    public void function expectNotToExist( any message, any detail, struct options = {} ) {
        if ( this.exists( arguments.options ) ) {
            param arguments.message = "Found row(s) but expected none with constraints [#variables.utils.serializeBindings( this.getBindings(), variables.grammar )#]";
            param arguments.detail = "";

            throw( type = "TestBox.AssertionFailed", message = arguments.message, detail = arguments.detail );
        }
    }

    /*******************************************************************************\
    |                               select functions                                |
    \*******************************************************************************/

    /**
     * Runs the current select query.
     *
     * @columns     An optional column, list of columns, or array of columns to select.
     *              The selected columns before calling get will be restored after running the query.
     * @options     Any options to pass to `queryExecute`. Default: {}.
     *
     * @return      any
     */
    public any function get( any columns, struct options = {} ) {
        var originalColumns = getColumns();
        if ( !isNull( arguments.columns ) ) {
            select( arguments.columns );
        }
        var result = javacast( "null", "" );
        try {
            result = run( sql = this.toSql(), options = arguments.options );
        } finally {
            select( originalColumns );
        }
        return isNull( result ) ? javacast( "null", "" ) : result;
    }

    /**
     * Returns the first record returned from a query.
     *
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @return any
     */
    public any function first( struct options = {} ) {
        take( 1 );
        var results = getUsingReturnFormat( returnFormat = "array", options = arguments.options );
        if ( arrayIsEmpty( results ) ) {
            return {};
        }
        return results[ 1 ];
    }

    /**
     * Returns the first matching row for the configured query.
     * If no records are found, it throws an `EntityNotFound` exception.
     *
     * @errorMessage  An optional string error message or callback to produce
     *                a string error message.  If a callback is used, it is
     *                passed the QueryBuilder instance as the only argument.
     *
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @throws        EntityNotFound
     *
     * @return        struct
     */
    public any function firstOrFail( any errorMessage, struct options = {} ) {
        var result = first( arguments.options );
        if ( structIsEmpty( result ) ) {
            param arguments.errorMessage = "No rows found with constraints [#variables.utils.serializeBindings( this.getBindings(), variables.grammar )#]";
            if ( isClosure( arguments.errorMessage ) || isCustomFunction( arguments.errorMessage ) ) {
                arguments.errorMessage = arguments.errorMessage( this );
            }
            throw( type = "RecordNotFound", message = arguments.errorMessage );
        }
        return result;
    }

    /**
     * Returns the last record returned from a query.
     *
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @return any
     */
    public any function last( struct options = {} ) {
        var results = getUsingReturnFormat( returnFormat = "array", options = arguments.options );
        if ( arrayIsEmpty( results ) ) {
            return {};
        }
        return results[ results.len() ];
    }

    /**
     * Adds an id constraint to the query and returns the first record from the query.
     *
     * @id The id value to look up.
     * @idColumn The name of the id column to constrain.  Default: "id".
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @return any
     */
    public any function find( required any id, string idColumn = "id", struct options = {} ) {
        where( idColumn, "=", arguments.id );
        return first( options = arguments.options );
    }

    /**
     * Returns the first record with the id value as the primary key.
     * If no record is found, it throws an `EntityNotFound` exception.
     *
     * @id            The id value to find.
     * @idColumn      The name of the id column. Default: `id`.
     * @errorMessage  An optional string error message to be used in the exception.
     *
     * @throws        RecordNotFound
     *
     * @return        struct
     */
    public any function findOrFail(
        required any id,
        string idColumn = "id",
        any errorMessage,
        struct options = {}
    ) {
        var row = this.find( arguments.id, arguments.idColumn, arguments.options );
        if ( structIsEmpty( row ) ) {
            param arguments.errorMessage = "No record found with [#idColumn#] column equal to [#arguments.id#].";
            throw( type = "RecordNotFound", message = arguments.errorMessage );
        }
        return row;
    }

    /**
     * Returns the first value of a column in a query.
     *
     * @column The column for which to retrieve the value.
     * @defaultValue The default value to use if no records are found.
     * @throwWhenNotFound A flag to throw an exception if no records are found instead.
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @return any
     */
    public any function value(
        required any column,
        string defaultValue = "",
        boolean throwWhenNotFound = false,
        struct options = {}
    ) {
        take( 1 );
        var result = getUsingReturnFormat(
            returnFormat = "query",
            columns = arguments.column,
            options = arguments.options
        );
        if ( result.recordCount <= 0 ) {
            if ( arguments.throwWhenNotFound ) {
                throw(
                    type = "RecordCountException",
                    message = "Expected at least one row to be returned for `value` function."
                );
            } else {
                return arguments.defaultValue;
            }
        } else {
            var firstColumnName = getFunctionList().keyExists( "queryColumnList" ) ? queryColumnList( result ).listFirst() : getMetadata(
                result
            )[ 1 ].name
            return result[ firstColumnName ][ 1 ];
        }
    }

    /**
     * Returns the first value of a column in a query using an expression.
     *
     * @column The string to use as an expression to retrieve the value.
     * @defaultValue The default value to use if no records are found.
     * @throwWhenNotFound A flag to throw an exception if no records are found instead.
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @return any
     */
    public any function valueRaw(
        required string column,
        string defaultValue = "",
        boolean throwWhenNotFound = false,
        struct options = {}
    ) {
        arguments.column = raw( arguments.column );
        return value( argumentCollection = arguments );
    }

    /**
     * Returns an array of values for a column in a query.
     *
     * @column The column for which to retrieve the values.
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @return [any]
     */
    public array function values( required any column, struct options = {} ) {
        var result = getUsingReturnFormat(
            returnFormat = "query",
            columns = arguments.column,
            options = arguments.options
        );
        var functionList = getFunctionList();
        var columnName = functionList.keyExists( "queryColumnList" ) ? queryColumnList( result ).listFirst() : getMetadata(
            result
        )[ 1 ].name;
        if ( functionList.keyExists( "queryColumnData" ) ) {
            return queryColumnData( result, columnName );
        }
        var results = [];
        for ( var row in result ) {
            results.append( row[ columnName ] );
        }
        return results;
    }

    /**
     * Returns an array of values for a raw expression in a query.
     *
     * @column The sql to use as an expression to retrieve the values.
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @return [any]
     */
    public any function valuesRaw( required string column, struct options = {} ) {
        arguments.column = raw( arguments.column );
        return values( argumentCollection = arguments );
    }

    /**
     * Get all the values of a column in a query and return it as a single string glued together.
     *
     * @column The name of the column from which to extract the values.
     * @glue The string to use when joining the columns together.
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @return string
     */
    public string function implode( required string column, string glue = "", struct options = {} ) {
        return arrayToList( values( argumentCollection = arguments ), glue );
    }

    /**
     * Retrieve the results of the query in chunks.  The number of items
     * retrieved at a time is determined by the `max` parameter. Each
     * chunk of items will be passed to the callback provided.
     *
     * @max      The number of results to retrieve at a time.
     * @callback The callback to call with each chunk of results.
     * @options  Any options to pass to `queryExecute`. Default: {}.
     *
     * @return   qb.models.Query.QueryBuilder
     */
    public QueryBuilder function chunk( required numeric max, required callback, struct options = {} ) {
        if ( arguments.max <= 0 ) {
            throw( type = "InvalidChunkSize", message = "Chunk size must be greater than zero." );
        }
        var count = getCountForPagination( options = options );
        for ( var i = 1; i <= count; i += max ) {
            var shouldContinue = callback(
                variables
                    .limit( max )
                    .offset( i - 1 )
                    .get( options = arguments.options )
            );
            if ( !isNull( shouldContinue ) && !shouldContinue ) {
                break;
            }
        }
        return this;
    }

    /**
     * Retrieves the columns for the configured table.
     *
     * @asQuery     Flag to retrieve the columnList as a query instead of an array. Default: false.
     * @datasource  Optional datasource to from which to retrieve the columnList.
     *
     * @throws      MissingTable
     *
     * @return      Query | Array<string>
     */
    public any function columnList( boolean asQuery = false, string datasource ) {
        if ( isNull( getTableName() ) || !isSimpleValue( getTableName() ) || getTableName() == "" ) {
            throw( type = "MissingTable", message = "A simple table is required to use `columnList`." );
        }

        var attrs = { "type": "Columns", "name": "local.columnList", "table": variables.tableName };
        if ( !isNull( arguments.datasource ) ) {
            attrs[ "datasource" ] = arguments.datasource;
        }
        cfdbinfo( attributeCollection = attrs );

        if ( arguments.asQuery ) {
            return local.columnList;
        } else {
            return listToArray( local.columnList.valueList( "column_name" ) );
        }
    }

    /**
     * Delegates select execution to the lazily instantiated executor.
     */
    private any function run( required string sql, struct options = {} ) {
        return getCollaborator( "QueryExecutor" ).run( this, arguments.sql, arguments.options );
    }

    /**
     * Delegates grammar execution while preserving the builder's established
     * test seam and supporting collaborators operating on subclasses.
     */
    public any function runQuery(
        required string sql,
        struct options = {},
        string returnObject = "query",
        array bindings
    ) {
        var bindingsDefinition = { provided: !isNull( arguments.bindings ) };
        if ( bindingsDefinition.provided ) {
            bindingsDefinition.value = arguments.bindings;
        }
        return getCollaborator( "QueryExecutor" ).runQuery(
            builder = this,
            sql = arguments.sql,
            options = arguments.options,
            returnObject = arguments.returnObject,
            bindingsDefinition = bindingsDefinition
        );
    }

    /*******************************************************************************\
    |                               utility functions                               |
    \*******************************************************************************/

    /**
     * Internal. Shared clause definitions must be detached before an in-place rewrite.
     */
    public boolean function hasSharedClauses() {
        return variables.clausesShared;
    }

    public QueryBuilder function setClausesShared( required boolean shared ) {
        variables.clausesShared = arguments.shared;
        return this;
    }

    /**
     * Internal. Only snapshots owned by a containing query can be shared on attachment.
     */
    public boolean function isAttachedSnapshot() {
        return variables.attachedSnapshot;
    }

    /**
     * Internal. Marks a detached copy for use as a nested query.
     */
    public QueryBuilder function markAttachedSnapshot() {
        variables.attachedSnapshot = true;
        return this;
    }

    /**
     * Returns whether the object is a JoinClause.
     * This exists because isInstanceOf is super slow!
     *
     * @returns boolean
     */
    public boolean function isJoin() {
        return false;
    }

    /**
     * Creates a new query using the same Grammar and QueryUtils.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function newQuery() {
        // Pass the collector through the same argument default as init() for engines
        // that treat an explicit null as an omitted argument.
        return createObject( "component", "qb.models.Query.QueryBuilder" ).inheritConfiguration(
            this,
            isNull( variables.paginationCollector ) ? javacast( "null", "" ) : variables.paginationCollector
        );
    }

    /**
     * Clones the current query. Changes through builder methods are isolated.
     * Internal bindings and clauses reached through getters are shared and read-only.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function clone() {
        return getCollaborator( "QueryExecutor" ).cloneBuilder( this );
    }

    /**
     * Clones all query state except the root WHERE predicates and their bindings.
     * As with clone(), shared clauses are detached before alias rewrites.
     */
    public QueryBuilder function cloneWithoutWheres() {
        return getCollaborator( "QueryExecutor" ).cloneBuilder( this, false );
    }


    /**
     * Wrap up any sql in an Expression.
     * Expressions are not parameterized or escaped in any way.
     *
     * @sql The raw sql to wrap up in an Expression.
     *
     * @return qb.models.Query.Expression
     */
    public Expression function raw( required string sql, array bindings = [] ) {
        return new qb.models.Query.Expression( arguments.sql, arguments.bindings );
    }

    /**
     * Wraps up items into a CONCAT expression.
     * This is provided since different engines have different syntax for CONCAT.
     *
     * @alias The alias for the CONCAT expression
     * @items The items in the CONCAT expression, either a list or an array.
     *
     * @return qb.models.Query.Expression
     */
    public Expression function concat( required string alias, required any items, array bindings = [] ) {
        return new qb.models.Query.Expression(
            variables.grammar.compileConcat( arguments.alias, arrayWrap( value = arguments.items, explodeList = true ) ),
            arguments.bindings
        );
    }

    private any function withGrammarWrapping( required string compiler, required struct compilerArguments ) {
        var grammar = getGrammar();
        grammar.pushShouldWrapValuesContext( getShouldWrapValues() );
        try {
            return invoke( grammar, arguments.compiler, arguments.compilerArguments );
        } finally {
            grammar.popShouldWrapValuesContext();
        }
    }

    /**
     * Returns the Builder compiled to grammar-specific sql.
     *
     * @return string
     */
    public string function toSQL( any showBindings = false ) {
        if ( getValidateDuplicateSelectColumns() && getAggregate().isEmpty() ) {
            getCollaborator( "QueryValidator" ).validateUniqueSelectColumns( getColumns(), getGrammar() );
        }
        var sql = withGrammarWrapping( "compileSelect", { "query": this } );

        if ( isBoolean( arguments.showBindings ) && arguments.showBindings == false ) {
            return sql;
        }

        var aggregateBindingExclusions = getAggregate().isEmpty()
         ? []
         : ( getUnions().isEmpty() ? [ "select", "orderBy" ] : [ "orderBy" ] );
        var bindings = getBindings( except = aggregateBindingExclusions );
        return getUtils().replaceBindings(
            sql,
            bindings,
            arguments.showBindings == "inline",
            getGrammar()
        );
    }

    /**
     * Dumps out the query using `writeDump` then returns the query instance for continued chaining.
     * Accepts all arguments that can be passed to `writeDump` as well as `showBindings` for the `toSQL` call.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function dump(
        any showBindings = false,
        string output = "browser",
        string format = "html",
        boolean abort = false,
        string label = "",
        boolean metainfo = false,
        numeric top = 9999,
        string show = "",
        string hide = "",
        numeric keys = 9999,
        boolean expand = true,
        boolean showUDFs = true
    ) {
        writeDump(
            var = this.toSQL( showBindings = arguments.showBindings ),
            output = arguments.output,
            format = arguments.format,
            abort = arguments.abort,
            label = arguments.label,
            metainfo = arguments.metainfo,
            top = arguments.top,
            show = arguments.show,
            hide = arguments.hide,
            keys = arguments.keys,
            expand = arguments.expand,
            showUDFs = arguments.showUDFs
        );
        return this;
    }

    /**
     * Sets the return format for the query.
     * The format can be a registered formatter name such as "array", "query", "none", or "struct".
     * Alternatively, the format can be a closure. The closure receives the query as its only argument,
     * and its result is returned as the result of the builder.
     *
     * @format A registered formatter name or closure.
     * @options Options passed to named return formatter factories.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function setReturnFormat( required any format, struct options = {} ) {
        if ( isClosure( arguments.format ) || isCustomFunction( arguments.format ) ) {
            variables.returnFormat = format;
        } else if (
            ( isStruct( arguments.format ) || isObject( arguments.format ) ) &&
            structKeyExists( arguments.format, "format" )
        ) {
            variables.returnFormat = arguments.format;
        } else {
            variables.returnFormat = getReturnFormatterRegistry().getReturnFormatter(
                arguments.format,
                arguments.options
            );
        }

        return this;
    }

    public QueryBuilder function mergeDefaultOptions( required struct options ) {
        structAppend( variables.defaultOptions, arguments.options, true );
        return this;
    }

    /**
     * Clears the parent query for this query builder instance.
     *
     * @return qb.models.Query.QueryBuilder
     */
    public QueryBuilder function clearParentQuery() {
        variables.parentQuery = javacast( "null", "" );
        return this;
    }

    /**
     * Runs the code inside the callback with the return format specified and then sets the return format back to its original value.
     *
     * @returnFormat A registered formatter name or closure.
     * @callback The code to execute with the given return format.
     * @options Options passed to named return formatter factories.
     *
     * @return any
     */
    public any function withReturnFormat( required any returnFormat, required any callback, struct options = {} ) {
        var originalReturnFormat = getReturnFormat();
        setReturnFormat( arguments.returnFormat, arguments.options );
        var result = javacast( "null", "" );
        try {
            result = callback();
        } finally {
            variables.returnFormat = originalReturnFormat;
        }
        return result;
    }

    /**
     * Executes get with a temporary return format without allocating a callback closure.
     */
    private any function getUsingReturnFormat( required any returnFormat, any columns, struct options = {} ) {
        var originalReturnFormat = getReturnFormat();
        setReturnFormat( arguments.returnFormat );
        var result = javacast( "null", "" );
        try {
            result = isNull( arguments.columns )
             ? get( options = arguments.options )
             : get( columns = arguments.columns, options = arguments.options );
        } finally {
            variables.returnFormat = originalReturnFormat;
        }
        return result;
    }

    /**
     * Converts the arguments passed in to it into an array.
     *
     * @return array
     */
    public array function normalizeToArray( required listOrArray, boolean identifierList = false ) {
        if ( isArray( arguments.listOrArray ) ) {
            return arguments.listOrArray;
        }

        if ( getUtils().isExpression( arguments.listOrArray ) ) {
            return [ arguments.listOrArray ];
        }

        try {
            var normalizedValue = trim( arguments.listOrArray );
        } catch ( any e ) {
            return [ arguments.listOrArray ];
        }
        if ( !find( ",", normalizedValue ) ) {
            return [ normalizedValue ];
        }

        var parts = arguments.identifierList && hasDelimitedIdentifier( normalizedValue )
         ? variables.grammar.getIdentifierParser().split( normalizedValue, "," )
         : normalizedValue.split( ",\s*" );
        var values = [];
        for ( var item in parts ) {
            values.append( trim( item ) );
        }
        return values;
    }

    private array function splitColumnList( required string columns ) {
        if ( find( ",", arguments.columns ) && hasDelimitedIdentifier( arguments.columns ) ) {
            return normalizeToArray( arguments.columns, true );
        }
        return listToArray( arguments.columns );
    }

    /**
     * Ensures the return value is an array, either by returning an array
     * or by returning the value wrapped in an array.
     *
     * @value        The value to ensure is an array.
     *
     * @doc_generic  any
     * @return       [any]
     */
    private array function arrayWrap( required any value, boolean explodeList = false ) {
        if ( isArray( arguments.value ) ) {
            return arguments.value;
        }

        if ( arguments.explodeList ) {
            // this handles lists with or without spaces after the comma
            return arraySlice( arguments.value.split( ",\s*" ), 1 );
        } else {
            return [ arguments.value ];
        }
    }

    /**
     * onMissingMethod serves the following purpose for Builder:
     *
     * `andWhere...` and `orWhere...` methods for all real `where...` methods
     * are dynamically available.  For example, the `whereNull` method
     * automatically can be called using `andWhereNull` or `orWhereNull`
     * with the combinator set appropriately.
     *
     * Magic `where` column methods are also available. If a method starts with
     * `where`, `andWhere`, or `orWhere` but doesn't match any other methods,
     * Builder assumes that what comes after is the column name to constrain.
     * All the other arguments to `where` are shifted accordingly.
     *
     * @return any
     */
    public any function onMissingMethod( string missingMethodName, struct missingMethodArguments ) {
        /*
         * If a parent query has been set, and has this exact method name,
         * forward on the method call to the parent query.
         */
        if (
            structKeyExists( variables, "parentQuery" ) && !isNull( variables.parentQuery ) && structKeyExists(
                variables.parentQuery,
                "populateQuery"
            ) && structKeyExists( variables.parentQuery, missingMethodName )
        ) {
            return invoke( variables.parentQuery.populateQuery( this ), missingMethodName, missingMethodArguments );
        }

        /*
         * This block handles dynamic `andWhere` methods.
         * If the method exists without the `and` we route the call there.
         * Otherwise, we go on to the next check.
         */
        if ( !arrayIsEmpty( reMatchNoCase( "andWhere.*", arguments.missingMethodName ) ) ) {
            var originalMethodName = mid( arguments.missingMethodName, 4, len( arguments.missingMethodName ) - 3 );
            if ( structKeyExists( variables, originalMethodName ) ) {
                missingMethodArguments.combinator = "and";
                return invoke( this, originalMethodName, missingMethodArguments );
            }
        }

        /*
         * This block handles dynamic `orWhere` methods.
         * If the method exists without the `and` we route the call there.
         * Otherwise, we go on to the next check.
         */
        if ( !arrayIsEmpty( reMatchNoCase( "orWhere.*", arguments.missingMethodName ) ) ) {
            var originalMethodName = mid( arguments.missingMethodName, 3, len( arguments.missingMethodName ) - 2 );
            // check if method without the `or` is a real method
            if ( structKeyExists( variables, originalMethodName ) ) {
                missingMethodArguments.combinator = "or";
                return invoke( this, originalMethodName, missingMethodArguments );
            }
        }

        /*
         * This block handles `where` methods with dynamic column names.
         * If detected, we shift the arguments over one and set the dynamic
         * column in the function name as the first column name.
         */
        if ( !arrayIsEmpty( reMatchNoCase( "^where(.+)", missingMethodName ) ) ) {
            var args = { "column": mid( missingMethodName, 6, len( missingMethodName ) - 5 ) };
            var missingArgsNames = structKeyArray( missingMethodArguments );
            for ( var i = 1; i <= missingArgsNames.len(); i++ ) {
                var key = missingArgsNames[ i ];
                if ( isNumeric( key ) ) {
                    args[ i + 1 ] = missingMethodArguments[ key ];
                } else {
                    args[ key ] = missingMethodArguments[ key ];
                }
            }
            return where( argumentCollection = args );
        }

        /*
         * This block handles `andWhere` methods with dynamic column names.
         * If detected, we shift the arguments over one and set the dynamic
         * column in the function name as the first column name.
         */
        if ( !arrayIsEmpty( reMatchNoCase( "^andWhere(.+)", missingMethodName ) ) ) {
            var args = { "column": mid( missingMethodName, 9, len( missingMethodName ) - 8 ) };
            var missingArgsNames = structKeyArray( missingMethodArguments );
            for ( var i = 1; i <= missingArgsNames.len(); i++ ) {
                var key = missingArgsNames[ i ];
                if ( isNumeric( key ) ) {
                    args[ i + 1 ] = missingMethodArguments[ key ];
                } else {
                    args[ key ] = missingMethodArguments[ key ];
                }
            }
            return andWhere( argumentCollection = args );
        }

        /*
         * This block handles `orWhere` methods with dynamic column names.
         * If detected, we shift the arguments over one and set the dynamic
         * column in the function name as the first column name.
         */
        if ( !arrayIsEmpty( reMatchNoCase( "^orWhere(.+)", missingMethodName ) ) ) {
            var args = { "column": mid( missingMethodName, 8, len( missingMethodName ) - 7 ) };
            var missingArgsNames = structKeyArray( missingMethodArguments );
            for ( var i = 1; i <= missingArgsNames.len(); i++ ) {
                var key = missingArgsNames[ i ];
                if ( isNumeric( key ) ) {
                    args[ i + 1 ] = missingMethodArguments[ key ];
                } else {
                    args[ key ] = missingMethodArguments[ key ];
                }
            }
            return orWhere( argumentCollection = args );
        }

        /*
         * If a parent query has been set, populate it with this query
         * and then forward on the method call to the parent query.
         */
        if (
            structKeyExists( variables, "parentQuery" ) && !isNull( variables.parentQuery ) && structKeyExists(
                variables.parentQuery,
                "populateQuery"
            )
        ) {
            return invoke( variables.parentQuery.populateQuery( this ), missingMethodName, missingMethodArguments );
        }

        throw( type = "QBMissingMethod", message = "Method does not exist on QueryBuilder [#missingMethodName#]" );
    }

    /**
     * Applies a column formatter to a column, if one is set.
     *
     * @column   The column to format.
     *
     * @returns  The formatted column.
     */
    function applyColumnFormatter( column ) {
        if ( !isSimpleValue( arguments.column ) ) {
            return arguments.column;
        }
        // Arrow paths are normalized later so only the relational column is formatted.
        if (
            find( "->", arguments.column ) &&
            ( !hasDelimitedIdentifier( arguments.column ) || getJsonPathStart( arguments.column ) )
        ) {
            return arguments.column;
        }
        return variables.columnFormatter( arguments.column );
    }

    public QueryBuilder function setGrammar( required grammar ) {
        if ( !this.getBindings().isEmpty() ) {
            throw(
                type = "QBSetGrammarWithBindingsError",
                message = "You cannot switch grammars after adding bindings.  Please set the grammar before adding bindings.",
                detail = "The easiest way to fix this error is to set the grammar before any other actions on the query builder."
            );
        }
        if ( variables.grammarCompiledFrom || variables.grammarCompiledJoin ) {
            throw(
                type = "QBSetGrammarAfterCompilationError",
                message = "You cannot switch grammars after adding a grammar-compiled subquery.",
                detail = "Set the grammar before adding derived tables, subquery joins, or lateral joins."
            );
        }
        variables.grammar = arguments.grammar;
        return this;
    }

    public QueryBuilder function withoutWrappingValues() {
        variables.shouldWrapValues = false;
        return this;
    }

    public QueryBuilder function withWrappingValues() {
        variables.shouldWrapValues = true;
        return this;
    }

    public any function getShouldWrapValues() {
        if ( isNull( variables.shouldWrapValues ) ) {
            return javacast( "null", "" );
        }
        return variables.shouldWrapValues;
    }

}
