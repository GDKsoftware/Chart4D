{*******************************************************}
{                                                       }
{       Chart4D Library - Editorial data charts         }
{                                                       }
{          Copyright(c) 2026 GDK Software               }
{                All rights reserved                    }
{                                                       }
{             Licensed under MIT License                }
{                                                       }
{*******************************************************}
unit Chart4D.Svg.Element;

/// <summary>
/// The element tree the SVG canvas builds before it writes markup, so a group can take
/// over the presentation attributes all its children share.
/// </summary>

interface

uses
  System.Generics.Collections;

type
  /// <summary>One attribute of an element, with its value unescaped.</summary>
  TSvgAttribute = record
    /// <summary>The attribute name, such as <c>fill</c>.</summary>
    Name: string;
    /// <summary>The value, escaped only when the element is written.</summary>
    Value: string;

    /// <summary>Creates an attribute.</summary>
    class function Create(const Name, Value: string): TSvgAttribute; static;
  end;

  /// <summary>
  /// An SVG element with its attributes in order, its text and its child elements; or, made
  /// with <c>FromMarkup</c>, a piece of finished markup that is written as it is.
  /// </summary>
  TSvgElement = class
  private
    FName: string;
    FAttributes: TList<TSvgAttribute>;
    FText: string;
    FMarkup: string;
    FChildren: TObjectList<TSvgElement>;

    function IndexOfAttribute(const Name: string): Integer;
    function OpenTag: string;
    function IsContainer: Boolean;
    function Affects(const AttributeName: string): Boolean;
    function IsSharedByChildren(const AttributeName: string; out Value: string): Boolean;

  public
    /// <summary>Returns a piece of finished markup, written as it is and never restyled.</summary>
    class function FromMarkup(const Markup: string): TSvgElement; static;

    /// <summary>Creates an empty element named <c>Name</c>.</summary>
    constructor Create(const Name: string);
    /// <summary>Frees the attributes and the child elements.</summary>
    destructor Destroy; override;

    /// <summary>Sets an attribute, replacing a value it already had.</summary>
    procedure SetAttribute(const Name, Value: string);
    /// <summary>Whether the element has the attribute; when it does, <c>Value</c> holds it.</summary>
    function TryGetAttribute(const Name: string; out Value: string): Boolean;
    /// <summary>Removes an attribute, if the element has it.</summary>
    procedure RemoveAttribute(const Name: string);
    /// <summary>Adds a child element, which this element then owns.</summary>
    procedure AddChild(const Child: TSvgElement);
    /// <summary>
    /// Moves every presentation attribute that all children it applies to share, with the
    /// same value, from those children to this element, so the children inherit it. An
    /// attribute that does not apply to an element is left out of the comparison: a fill
    /// to a line, a font to a shape, either to an image. A child group or piece of markup
    /// counts as affected by every attribute, so a group never takes over what one of them
    /// would then inherit differently; it also never gives up its own attributes, so a
    /// part keeps what it was given.
    /// </summary>
    procedure HoistSharedAttributes;
    /// <summary>Returns the element and everything in it as markup, one element per line.</summary>
    function ToMarkup: string;

    /// <summary>The text content, unescaped, for a <c>text</c> or <c>title</c> element.</summary>
    property Text: string read FText write FText;
    /// <summary>The child elements, in drawing order.</summary>
    property Children: TObjectList<TSvgElement> read FChildren;
  end;

implementation

uses
  System.StrUtils,
  System.SysUtils,
  Chart4D.Svg.Markup;

const
  ElementSeparator = #10;
  { Presentation attributes a group can take over from its children. }
  FillAttributes: TArray<string> = ['fill', 'fill-opacity'];
  StrokeAttributes: TArray<string> = ['stroke', 'stroke-width', 'stroke-opacity', 'stroke-dasharray',
                                      'stroke-linejoin', 'stroke-miterlimit'];
  FontAttributes: TArray<string> = ['font-family', 'font-size', 'font-weight', 'text-anchor'];
  TextElement = 'text';
  LineElement = 'line';
  ImageElement = 'image';
  GroupElement = 'g';

class function TSvgAttribute.Create(const Name, Value: string): TSvgAttribute;
begin
  Result.Name := Name;
  Result.Value := Value;
end;

class function TSvgElement.FromMarkup(const Markup: string): TSvgElement;
begin
  Result := TSvgElement.Create('');
  Result.FMarkup := Markup;
end;

constructor TSvgElement.Create(const Name: string);
begin
  inherited Create;
  FName := Name;
  FAttributes := TList<TSvgAttribute>.Create;
  FChildren := TObjectList<TSvgElement>.Create(True);
end;


destructor TSvgElement.Destroy;
begin
  FChildren.Free;
  FAttributes.Free;
  inherited Destroy;
end;

procedure TSvgElement.SetAttribute(const Name, Value: string);
begin
  const Index = IndexOfAttribute(Name);
  const Attribute = TSvgAttribute.Create(Name, Value);
  const IsNew = (Index < 0);
  if IsNew then
    FAttributes.Add(Attribute)
  else
    FAttributes[Index] := Attribute;
end;

function TSvgElement.TryGetAttribute(const Name: string; out Value: string): Boolean;
begin
  Value := '';
  const Index = IndexOfAttribute(Name);
  Result := (Index >= 0);
  if Result then
    Value := FAttributes[Index].Value;
end;

procedure TSvgElement.RemoveAttribute(const Name: string);
begin
  const Index = IndexOfAttribute(Name);
  const HasAttribute = (Index >= 0);
  if HasAttribute then
    FAttributes.Delete(Index);
end;

procedure TSvgElement.AddChild(const Child: TSvgElement);
begin
  FChildren.Add(Child);
end;

procedure TSvgElement.HoistSharedAttributes;
begin
  const Hoistable: TArray<string> = FillAttributes + StrokeAttributes + FontAttributes;
  for var AttributeName in Hoistable do
  begin
    var SharedValue: string;
    if not IsSharedByChildren(AttributeName, SharedValue) then
      Continue;

    SetAttribute(AttributeName, SharedValue);
    for var Child in FChildren do
    begin
      Child.RemoveAttribute(AttributeName);
    end;
  end;
end;

function TSvgElement.ToMarkup: string;
begin
  if FName.IsEmpty then
    Exit(FMarkup);

  const HasText = not FText.IsEmpty;
  const HasChildren = (FChildren.Count > 0);
  if not (HasText or HasChildren) then
    Exit(Format('<%s/>', [OpenTag]));

  if not HasChildren then
    Exit(Format('<%s>%s</%s>', [OpenTag, TSvgMarkup.EscapeText(FText), FName]));

  const Builder = TStringBuilder.Create;
  try
    Builder.Append(Format('<%s>', [OpenTag]));
    Builder.Append(ElementSeparator);
    for var Child in FChildren do
    begin
      Builder.Append(Child.ToMarkup);
      Builder.Append(ElementSeparator);
    end;
    Builder.Append(Format('</%s>', [FName]));
    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

function TSvgElement.IndexOfAttribute(const Name: string): Integer;
begin
  for var Index := 0 to FAttributes.Count - 1 do
  begin
    if FAttributes[Index].Name = Name then
      Exit(Index);
  end;

  Result := -1;
end;

function TSvgElement.OpenTag: string;
begin
  var Parts: TArray<string> := [FName];
  for var Attribute in FAttributes do
  begin
    Parts := Parts + [Format('%s="%s"', [Attribute.Name, TSvgMarkup.EscapeAttribute(Attribute.Value)])];
  end;

  Result := string.Join(' ', Parts);
end;

function TSvgElement.IsContainer: Boolean;
begin
  Result := FName.IsEmpty or (FName = GroupElement);
end;

function TSvgElement.Affects(const AttributeName: string): Boolean;
begin
  if IsContainer then
    Exit(True);

  if FName = ImageElement then
    Exit(False);

  const IsFontAttribute = MatchStr(AttributeName, FontAttributes);
  if IsFontAttribute then
    Exit(FName = TextElement);

  const IsFillAttribute = MatchStr(AttributeName, FillAttributes);
  if IsFillAttribute then
    Exit(FName <> LineElement);

  Result := True;
end;

function TSvgElement.IsSharedByChildren(const AttributeName: string; out Value: string): Boolean;
begin
  Value := '';
  var HasAffectedChild := False;
  for var Child in FChildren do
  begin
    if not Child.Affects(AttributeName) then
      Continue;

    if Child.IsContainer then
      Exit(False);

    var ChildValue: string;
    if not Child.TryGetAttribute(AttributeName, ChildValue) then
      Exit(False);

    const DiffersFromOthers = HasAffectedChild and (ChildValue <> Value);
    if DiffersFromOthers then
      Exit(False);

    Value := ChildValue;
    HasAffectedChild := True;
  end;

  Result := HasAffectedChild;
end;

end.
