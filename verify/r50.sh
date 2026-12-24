set +e
mkdir p; cd p
mkdir -p 'external'; cat > 'external/ОтчетПоВлажности.xml' <<'XX'
<?xml version="1.0" encoding="UTF-8"?>
<MetaDataObject xmlns="http://v8.1c.ru/8.3/MDClasses" xmlns:cfg="http://v8.1c.ru/8.1/data/enterprise/current-config" xmlns:v8="http://v8.1c.ru/8.1/data/core" xmlns:xr="http://v8.1c.ru/8.3/xcf/readable" xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" version="2.20">
	<ExternalReport uuid="fe53f858-eb3b-5a6f-a48a-38d7e186d598">
		<Properties>
			<Name>ОтчетПоВлажности</Name>
		</Properties>
		<ChildObjects>
			<Attribute uuid="f3ff7ae7-24a1-507a-aa70-27d953e920e4">
				<Properties>
					<Name>Грядка</Name>
					<Type><v8:Type>cfg:CatalogRef.Грядки</v8:Type></Type>
				</Properties>
			</Attribute>
			<Template>Схема</Template>
		</ChildObjects>
	</ExternalReport>
</MetaDataObject>
XX
mkdir -p 'external/ОтчетПоВлажности/Ext'; cat > 'external/ОтчетПоВлажности/Ext/ObjectModule.bsl' <<'XX'
Функция Влажность() Экспорт
	Возврат Справочники.Грядки.ПустаяСсылка();
КонецФункции
XX
mkdir -p 'external/ОтчетПоВлажности/Templates/Схема/Ext'; cat > 'external/ОтчетПоВлажности/Templates/Схема/Ext/Template.xml' <<'XX'
<?xml version="1.0" encoding="UTF-8"?>
<DataCompositionSchema xmlns="http://v8.1c.ru/8.1/data-composition-system/schema" xmlns:v8="http://v8.1c.ru/8.1/data/core" xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
	<dataSource><name>Источник1</name><dataSourceType>Local</dataSourceType></dataSource>
	<dataSet xsi:type="DataSetQuery"><name>Набор1</name><dataSource>Источник1</dataSource><query>ВЫБРАТЬ Г.Ссылка ИЗ Справочник.Грядки КАК Г</query></dataSet>
</DataCompositionSchema>
XX
mkdir -p 'external/ОтчетПоВлажности/Templates'; cat > 'external/ОтчетПоВлажности/Templates/Схема.xml' <<'XX'
<?xml version="1.0" encoding="UTF-8"?>
<MetaDataObject xmlns="http://v8.1c.ru/8.3/MDClasses" xmlns:cfg="http://v8.1c.ru/8.1/data/enterprise/current-config" xmlns:v8="http://v8.1c.ru/8.1/data/core" xmlns:xr="http://v8.1c.ru/8.3/xcf/readable" xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" version="2.20">
	<Template uuid="d564dbc8-c220-5b8f-aec9-f6a4d6079312">
		<Properties>
			<Name>Схема</Name>
			<TemplateType>DataCompositionSchema</TemplateType>
		</Properties>
	</Template>
</MetaDataObject>
XX
mkdir -p 'base'; cat > 'base/Configuration.xml' <<'XX'
<?xml version="1.0" encoding="UTF-8"?>
<MetaDataObject xmlns="http://v8.1c.ru/8.3/MDClasses" xmlns:cfg="http://v8.1c.ru/8.1/data/enterprise/current-config" xmlns:v8="http://v8.1c.ru/8.1/data/core" xmlns:xr="http://v8.1c.ru/8.3/xcf/readable" xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" version="2.20">
	<Configuration uuid="155f7b72-ee03-52c8-bc97-6426b89ea580">
		<Properties>
			<Name>Теплица</Name>
			<ScriptVariant>Russian</ScriptVariant>
		</Properties>
		<ChildObjects>
			<Catalog>Грядки</Catalog>
		</ChildObjects>
	</Configuration>
</MetaDataObject>
XX
mkdir -p 'base/Catalogs'; cat > 'base/Catalogs/Грядки.xml' <<'XX'
<?xml version="1.0" encoding="UTF-8"?>
<MetaDataObject xmlns="http://v8.1c.ru/8.3/MDClasses" xmlns:cfg="http://v8.1c.ru/8.1/data/enterprise/current-config" xmlns:v8="http://v8.1c.ru/8.1/data/core" xmlns:xr="http://v8.1c.ru/8.3/xcf/readable" xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" version="2.20">
	<Catalog uuid="9658ed1f-8286-5691-b495-528c9701f3a6">
		<Properties>
			<Name>Грядки</Name>
		</Properties>
		<ChildObjects>
		</ChildObjects>
	</Catalog>
</MetaDataObject>
XX
cd ..; up p bsl
for a in 'find_references {"repo":"r","object":"Catalog.Грядки"}' 'get_data_links {"repo":"r","object":"Catalog.Грядки","direction":"in"}' 'get_object_structure {"repo":"r","full_name":"ExternalReport.ОтчетПоВлажности"}' 'get_object_profile {"repo":"r","full_name":"Report.ОтчетПоВлажности"}' 'get_dcs_schema {"repo":"r","full_name":"ExternalReport.ОтчетПоВлажности.Template.Схема"}'; do echo "== $a"; mcp "${a%% *}" "${a#* }" | short 700; done; down; sql p "select full_name from metadata_objects"
